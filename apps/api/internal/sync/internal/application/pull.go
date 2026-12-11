package application

import (
	"context"
	"sort"
	"time"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// PullResult is one page of changes in cursor order.
type PullResult struct {
	Changes    map[domain.Collection][]domain.Record
	NextCursor int64
	HasMore    bool
}

// Pull returns the changes of a user after a server cursor.
type Pull struct {
	uow    UnitOfWork
	users  domain.Users
	stores []domain.Store
}

// NewPull returns the use case reading through uow from the given stores. users tells whether the
// caller still exists.
func NewPull(uow UnitOfWork, users domain.Users, stores []domain.Store) *Pull {
	return &Pull{uow: uow, users: users, stores: stores}
}

// Execute reads, from one snapshot, the changes of every store after cursor (entriesFrom limits diary
// entries to that date and later), merges them by server_seq and cuts the page at limits.SyncPageMax.
// NextCursor is the sequence of the last record on the page, or the cursor itself when there is none;
// HasMore says another request is needed. One snapshot plus the per-user lock of Push means a push is
// seen whole or not at all, so the cursor never skips a record.
func (p *Pull) Execute(ctx context.Context, userID string, cursor int64, entriesFrom *time.Time) (PullResult, error) {
	var all []taggedChange
	full := false
	err := p.uow.Read(ctx, func(q domain.Querier) error {
		if err := requireUser(ctx, p.users, q, userID); err != nil {
			return err
		}
		for _, store := range p.stores {
			changes, err := store.Changes(ctx, q, userID, cursor, limits.SyncPageMax, entriesFrom)
			if err != nil {
				return err
			}
			// A store that filled its page may hold more beyond it.
			full = full || len(changes) >= limits.SyncPageMax
			for _, c := range changes {
				all = append(all, taggedChange{collection: store.Collection(), change: c})
			}
		}
		return nil
	})
	if err != nil {
		return PullResult{}, err
	}
	sort.Slice(all, func(i, j int) bool { return all[i].change.Seq < all[j].change.Seq })
	result := PullResult{Changes: map[domain.Collection][]domain.Record{}, NextCursor: cursor, HasMore: full}
	if len(all) > limits.SyncPageMax {
		all, result.HasMore = all[:limits.SyncPageMax], true
	}
	for _, t := range all {
		result.Changes[t.collection] = append(result.Changes[t.collection], t.change.Record)
		result.NextCursor = t.change.Seq
	}
	return result, nil
}

type taggedChange struct {
	collection domain.Collection
	change     domain.Change
}
