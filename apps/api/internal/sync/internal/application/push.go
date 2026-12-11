package application

import (
	"time"

	"context"
	"encoding/json"
	"fmt"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// PushInput is the batch of one push: the raw contract JSON of each record, per collection.
type PushInput map[domain.Collection][]json.RawMessage

// Total is the number of records in the batch.
func (in PushInput) Total() int {
	n := 0
	for _, records := range in {
		n += len(records)
	}
	return n
}

// Refusal names a record the server refused.
type Refusal struct {
	Collection domain.Collection
	Key        string
	Code       domain.RejectionCode
}

// PushResult is the answer to a push. Records not named in Rejected were accepted. Versions holds, per
// collection, the records for which the server kept or changed its own version; the phone replaces its
// rows with them.
type PushResult struct {
	Rejected []Refusal
	Versions map[domain.Collection][]domain.Record
}

// Push applies a batch from one phone.
type Push struct {
	uow    UnitOfWork
	clock  clock.Clock
	users  domain.Users
	stores []domain.Store
}

// NewPush returns the use case writing through uow to the given stores, in this order. users tells
// whether the caller still exists.
func NewPush(uow UnitOfWork, clk clock.Clock, users domain.Users, stores []domain.Store) *Push {
	return &Push{uow: uow, clock: clk, users: users, stores: stores}
}

// Execute applies the batch in one transaction under the user's advisory lock. For each record it
// decodes and validates through the owner's store, clamps its timestamps to the server's now, reads the
// stored stamp, lets Resolve decide (last writer wins) and writes the winners in a savepoint of their
// own: a refused record rolls back alone, the rest goes on. Any other error aborts the whole batch.
// A batch over limits.SyncPushMax records is domain.ErrInvalidRequest; a caller that no longer exists
// is domain.ErrAccountGone.
func (p *Push) Execute(ctx context.Context, userID string, in PushInput) (PushResult, error) {
	if in.Total() > limits.SyncPushMax {
		return PushResult{}, fmt.Errorf("%w: more than %d records", domain.ErrInvalidRequest, limits.SyncPushMax)
	}
	result := PushResult{Rejected: []Refusal{}, Versions: map[domain.Collection][]domain.Record{}}
	err := p.uow.Write(ctx, userID, func(tx Tx) error {
		if err := requireUser(ctx, p.users, tx, userID); err != nil {
			return err
		}
		now := p.clock.Now()
		for _, store := range p.stores {
			payloads := in[store.Collection()]
			if len(payloads) == 0 {
				continue
			}
			if err := p.pushCollection(ctx, tx, userID, store, payloads, now, &result); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return PushResult{}, err
	}
	return result, nil
}

// incoming is a decoded record of the batch with what clamping did to it.
type incoming struct {
	rec     domain.Record
	clamped bool
}

func (p *Push) pushCollection(ctx context.Context, tx Tx, userID string, store domain.Store, payloads []json.RawMessage, now time.Time, result *PushResult) error {
	collection := store.Collection()
	valid, refused, err := decode(store, payloads, now)
	if err != nil {
		return err
	}
	stored, err := store.Stored(ctx, tx, userID, keysOf(valid, refused))
	if err != nil {
		return err
	}
	var versionKeys []string
	record := func(key string, o domain.Outcome) {
		if o.Rejected != "" {
			result.Rejected = append(result.Rejected, Refusal{Collection: collection, Key: key, Code: o.Rejected})
		}
		if o.SendVersion {
			versionKeys = append(versionKeys, key)
		}
	}
	for _, r := range refused {
		_, exists := stored[r.key]
		record(r.key, domain.Rejected(r.code, r.key != "" && exists))
	}
	for _, in := range valid {
		var storedAt *time.Time
		prev, exists := stored[in.rec.Key]
		if exists {
			storedAt = &prev.UpdatedAt
		}
		decision := domain.Resolve(in.rec.UpdatedAt, storedAt)
		if decision != domain.Apply {
			record(in.rec.Key, domain.Classify(decision, false))
			continue
		}
		err := tx.Savepoint(ctx, func(q domain.Querier) error { return store.Put(ctx, q, userID, in.rec) })
		if rej, ok := domain.RejectionOf(err); ok {
			record(in.rec.Key, domain.Rejected(rej.Code, exists))
			continue
		}
		if err != nil {
			return err
		}
		record(in.rec.Key, domain.Classify(decision, in.clamped))
	}
	if after, ok := store.(domain.AfterPusher); ok {
		if err := after.AfterPush(ctx, tx, userID); err != nil {
			return err
		}
	}
	return p.collectVersions(ctx, tx, userID, store, versionKeys, result)
}

// collectVersions reads the records of keys as they are stored now, after this batch was written, and
// adds them to the result. A key that no longer exists (a recent trimmed away) is skipped.
func (p *Push) collectVersions(ctx context.Context, tx Tx, userID string, store domain.Store, keys []string, result *PushResult) error {
	if len(keys) == 0 {
		return nil
	}
	current, err := store.Stored(ctx, tx, userID, keys)
	if err != nil {
		return err
	}
	seen := map[string]bool{}
	for _, key := range keys {
		if rec, ok := current[key]; ok && !seen[key] {
			seen[key] = true
			result.Versions[store.Collection()] = append(result.Versions[store.Collection()], rec)
		}
	}
	return nil
}

// refusedAtDecode is a record its store refused while decoding; the key is empty when unreadable.
type refusedAtDecode struct {
	key  string
	code domain.RejectionCode
}

// decode parses the payloads of one collection. A *Rejection from the store refuses that record only;
// any other error aborts the push. Timestamps are clamped to now, and of several records with one key
// only the latest is kept (the later in the batch on a tie), so a stale copy cannot overwrite a newer one.
func decode(store domain.Store, payloads []json.RawMessage, now time.Time) ([]incoming, []refusedAtDecode, error) {
	var (
		valid   []incoming
		refused []refusedAtDecode
		index   = map[string]int{}
	)
	for _, payload := range payloads {
		rec, err := store.Decode(payload)
		if rej, ok := domain.RejectionOf(err); ok {
			refused = append(refused, refusedAtDecode{key: rec.Key, code: rej.Code})
			continue
		}
		if err != nil {
			return nil, nil, err
		}
		var changedAt, changedDel bool
		rec.UpdatedAt, changedAt = domain.Clamp(rec.UpdatedAt, now)
		rec.DeletedAt, changedDel = domain.ClampPtr(rec.DeletedAt, now)
		in := incoming{rec: rec, clamped: changedAt || changedDel}
		if i, dup := index[rec.Key]; dup {
			if !in.rec.UpdatedAt.Before(valid[i].rec.UpdatedAt) {
				valid[i] = in
			}
			continue
		}
		index[rec.Key] = len(valid)
		valid = append(valid, in)
	}
	return valid, refused, nil
}

func keysOf(valid []incoming, refused []refusedAtDecode) []string {
	keys := make([]string, 0, len(valid)+len(refused))
	for _, in := range valid {
		keys = append(keys, in.rec.Key)
	}
	for _, r := range refused {
		if r.key != "" {
			keys = append(keys, r.key)
		}
	}
	return keys
}
