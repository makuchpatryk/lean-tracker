package infrastructure

import (
	"context"
	"encoding/json"
	"fmt"
	"time"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// RecentsStore stores recent products for sync (FR-010, FR-013). Its timestamp is last_used_at; a
// recent has no tombstone, and after every push the store keeps only the 20 newest rows of the user.
// The JSON of a record is the contract's SyncRecent.
type RecentsStore struct{}

// NewRecentsStore returns the store.
func NewRecentsStore() *RecentsStore { return &RecentsStore{} }

var (
	_ sync.Store       = (*RecentsStore)(nil)
	_ sync.AfterPusher = (*RecentsStore)(nil)
)

// Collection implements sync.Store.
func (*RecentsStore) Collection() sync.Collection { return sync.Recents }

const recentColumns = `product_key, product_snapshot, last_quantity::float8, last_unit, last_used_at`

// Decode implements sync.Store. The key is the product_key and UpdatedAt is last_used_at.
func (*RecentsStore) Decode(payload json.RawMessage) (sync.Record, error) {
	var wire openapi.SyncRecent
	if err := json.Unmarshal(payload, &wire); err != nil {
		return sync.Record{}, sync.Reject(sync.CodeValidation, "recent is not valid JSON of the contract")
	}
	rec := sync.Record{Key: wire.ProductKey, UpdatedAt: wire.LastUsedAt.UTC(), Payload: payload}
	snapshot, err := json.Marshal(wire.ProductSnapshot)
	if err != nil || wire.ProductSnapshot == nil {
		return rec, sync.Reject(sync.CodeValidation, "product_snapshot must be an object")
	}
	err = domain.ValidateRecent(domain.Recent{
		Key: wire.ProductKey, SnapshotSize: len(snapshot), Quantity: wire.LastQuantity,
		Unit: wire.LastUnit, LastUsedAt: wire.LastUsedAt,
	})
	if err != nil {
		if domain.ValidateProductKey(wire.ProductKey) != nil {
			rec.Key = ""
		}
		return rec, sync.Reject(sync.CodeValidation, err.Error())
	}
	return rec, nil
}

// Stored implements sync.Store.
func (*RecentsStore) Stored(ctx context.Context, q sync.Querier, userID string, keys []string) (map[string]sync.Record, error) {
	rows, err := q.Query(ctx, `select `+recentColumns+` from public.recents
where user_id = $1 and product_key = any($2::text[])`, userID, keys)
	if err != nil {
		return nil, fmt.Errorf("products: read stored recents: %w", err)
	}
	defer rows.Close()
	out := make(map[string]sync.Record, len(keys))
	for rows.Next() {
		rec, err := scanRecent(rows)
		if err != nil {
			return nil, err
		}
		out[rec.Key] = rec
	}
	return out, rows.Err()
}

// Put implements sync.Store.
func (*RecentsStore) Put(ctx context.Context, q sync.Querier, userID string, rec sync.Record) error {
	var wire openapi.SyncRecent
	if err := json.Unmarshal(rec.Payload, &wire); err != nil {
		return fmt.Errorf("products: put recent: %w", err)
	}
	snapshot, err := json.Marshal(wire.ProductSnapshot)
	if err != nil {
		return fmt.Errorf("products: put recent: %w", err)
	}
	_, err = q.Exec(ctx, `insert into public.recents
  (user_id, product_key, product_snapshot, last_quantity, last_unit, last_used_at, updated_at, server_seq)
values ($1::uuid, $2, $3::jsonb, $4, $5, $6, $6, nextval('public.sync_seq'))
on conflict (user_id, product_key) do update set
  product_snapshot = excluded.product_snapshot, last_quantity = excluded.last_quantity,
  last_unit = excluded.last_unit, last_used_at = excluded.last_used_at,
  updated_at = excluded.updated_at, server_seq = excluded.server_seq`,
		userID, rec.Key, string(snapshot), wire.LastQuantity, wire.LastUnit, rec.UpdatedAt)
	if err != nil {
		return fmt.Errorf("products: put recent: %w", err)
	}
	return nil
}

// AfterPush implements sync.AfterPusher: it deletes all but the 20 newest recents of userID, newest by
// last_used_at, product_key breaking a tie. The phone trims the same way after a pull, so both sides
// keep the same list without tombstones.
func (*RecentsStore) AfterPush(ctx context.Context, q sync.Querier, userID string) error {
	_, err := q.Exec(ctx, `delete from public.recents
where user_id = $1 and product_key in (
  select product_key from public.recents where user_id = $1
  order by last_used_at desc, product_key
  offset $2)`, userID, limits.RecentsKeep)
	if err != nil {
		return fmt.Errorf("products: trim recents: %w", err)
	}
	return nil
}

// Changes implements sync.Store.
func (*RecentsStore) Changes(ctx context.Context, q sync.Querier, userID string, afterSeq int64, limit int, _ *time.Time) ([]sync.Change, error) {
	rows, err := q.Query(ctx, `select `+recentColumns+`, server_seq from public.recents
where user_id = $1 and server_seq > $2
order by server_seq
limit $3`, userID, afterSeq, limit)
	if err != nil {
		return nil, fmt.Errorf("products: read recent changes: %w", err)
	}
	defer rows.Close()
	var out []sync.Change
	for rows.Next() {
		var seq int64
		rec, err := scanRecent(rows, &seq)
		if err != nil {
			return nil, err
		}
		out = append(out, sync.Change{Seq: seq, Record: rec})
	}
	return out, rows.Err()
}

func scanRecent(rows sync.Rows, extra ...any) (sync.Record, error) {
	var wire openapi.SyncRecent
	dest := append([]any{&wire.ProductKey, &wire.ProductSnapshot, &wire.LastQuantity, &wire.LastUnit, &wire.LastUsedAt}, extra...)
	if err := rows.Scan(dest...); err != nil {
		return sync.Record{}, fmt.Errorf("products: scan recent: %w", err)
	}
	wire.LastUsedAt = wire.LastUsedAt.UTC()
	payload, err := json.Marshal(wire)
	if err != nil {
		return sync.Record{}, fmt.Errorf("products: encode recent: %w", err)
	}
	return sync.Record{Key: wire.ProductKey, UpdatedAt: wire.LastUsedAt, Payload: payload}, nil
}
