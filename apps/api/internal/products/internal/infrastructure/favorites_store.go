package infrastructure

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgconn"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
	"example.com/lean-tracker/apps/api/internal/sync"
)

const constraintFavoritesPrimaryKey = "favorites_pkey"

// FavoritesStore stores favorites for sync (FR-009, FR-013). A favorite is identified by
// (user_id, product_key): the server has one row per key, deleted or not, and the id is only carried
// along (D-77). The JSON of a record is the contract's SyncFavorite.
type FavoritesStore struct{}

// NewFavoritesStore returns the store.
func NewFavoritesStore() *FavoritesStore { return &FavoritesStore{} }

var _ sync.Store = (*FavoritesStore)(nil)
var _ sync.Counter = (*FavoritesStore)(nil)

// Collection implements sync.Store.
func (*FavoritesStore) Collection() sync.Collection { return sync.Favorites }

const favoriteColumns = `id::text, product_key, product_snapshot, updated_at, deleted_at`

// Decode implements sync.Store. The key of the record is the product_key.
func (*FavoritesStore) Decode(payload json.RawMessage) (sync.Record, error) {
	var wire openapi.SyncFavorite
	if err := json.Unmarshal(payload, &wire); err != nil {
		return sync.Record{}, sync.Reject(sync.CodeValidation, "favorite is not valid JSON of the contract")
	}
	rec := sync.Record{Key: wire.ProductKey, UpdatedAt: wire.UpdatedAt.UTC(), DeletedAt: utcPtr(wire.DeletedAt), Payload: payload}
	if err := domain.ValidateProductKey(wire.ProductKey); err != nil {
		rec.Key = ""
		return rec, sync.Reject(sync.CodeValidation, err.Error())
	}
	if wire.Id == uuid.Nil {
		return rec, sync.Reject(sync.CodeValidation, "id is required")
	}
	if wire.UpdatedAt.IsZero() {
		return rec, sync.Reject(sync.CodeValidation, "updated_at is required")
	}
	snapshot, err := json.Marshal(wire.ProductSnapshot)
	if err != nil || wire.ProductSnapshot == nil {
		return rec, sync.Reject(sync.CodeValidation, "product_snapshot must be an object")
	}
	if err := domain.ValidateSnapshotSize(len(snapshot)); err != nil {
		return rec, sync.Reject(sync.CodeValidation, err.Error())
	}
	return rec, nil
}

// Stored implements sync.Store: the favorites of userID with these product keys.
func (*FavoritesStore) Stored(ctx context.Context, q sync.Querier, userID string, keys []string) (map[string]sync.Record, error) {
	rows, err := q.Query(ctx, `select `+favoriteColumns+` from public.favorites
where user_id = $1 and product_key = any($2::text[])`, userID, keys)
	if err != nil {
		return nil, fmt.Errorf("products: read stored favorites: %w", err)
	}
	defer rows.Close()
	out := make(map[string]sync.Record, len(keys))
	for rows.Next() {
		rec, err := scanFavorite(rows)
		if err != nil {
			return nil, err
		}
		out[rec.Key] = rec
	}
	return out, rows.Err()
}

// Count implements sync.Counter: the favorites of the user, deleted rows included (SEC1).
func (*FavoritesStore) Count(ctx context.Context, q sync.Querier, userID string) (int, error) {
	var n int
	if err := q.QueryRow(ctx, `select count(*) from public.favorites where user_id = $1`, userID).Scan(&n); err != nil {
		return 0, fmt.Errorf("products: count favorites: %w", err)
	}
	return n, nil
}

// Put implements sync.Store. The conflict target is the key; the stored id stays. An id that already
// belongs to another row of the table (another user's, or another key's) is refused as FORBIDDEN.
func (*FavoritesStore) Put(ctx context.Context, q sync.Querier, userID string, rec sync.Record) error {
	var wire openapi.SyncFavorite
	if err := json.Unmarshal(rec.Payload, &wire); err != nil {
		return fmt.Errorf("products: put favorite: %w", err)
	}
	snapshot, err := json.Marshal(wire.ProductSnapshot)
	if err != nil {
		return fmt.Errorf("products: put favorite: %w", err)
	}
	_, err = q.Exec(ctx, `insert into public.favorites (id, user_id, product_key, product_snapshot, updated_at, deleted_at, server_seq)
values ($1::uuid, $2::uuid, $3, $4::jsonb, $5, $6, nextval('public.sync_seq'))
on conflict (user_id, product_key) do update set
  product_snapshot = excluded.product_snapshot, updated_at = excluded.updated_at,
  deleted_at = excluded.deleted_at, server_seq = excluded.server_seq`,
		wire.Id.String(), userID, rec.Key, string(snapshot), rec.UpdatedAt, rec.DeletedAt)
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == codeUniqueViolation && pgErr.ConstraintName == constraintFavoritesPrimaryKey {
		return sync.Reject(sync.CodeForbidden, "favorite id is already used")
	}
	if err != nil {
		return fmt.Errorf("products: put favorite: %w", err)
	}
	return nil
}

// Changes implements sync.Store.
func (*FavoritesStore) Changes(ctx context.Context, q sync.Querier, userID string, afterSeq int64, limit int, _ *time.Time) ([]sync.Change, error) {
	rows, err := q.Query(ctx, `select `+favoriteColumns+`, server_seq from public.favorites
where user_id = $1 and server_seq > $2
order by server_seq
limit $3`, userID, afterSeq, limit)
	if err != nil {
		return nil, fmt.Errorf("products: read favorite changes: %w", err)
	}
	defer rows.Close()
	var out []sync.Change
	for rows.Next() {
		var seq int64
		rec, err := scanFavorite(rows, &seq)
		if err != nil {
			return nil, err
		}
		out = append(out, sync.Change{Seq: seq, Record: rec})
	}
	return out, rows.Err()
}

func scanFavorite(rows sync.Rows, extra ...any) (sync.Record, error) {
	var (
		wire openapi.SyncFavorite
		id   string
	)
	dest := append([]any{&id, &wire.ProductKey, &wire.ProductSnapshot, &wire.UpdatedAt, &wire.DeletedAt}, extra...)
	if err := rows.Scan(dest...); err != nil {
		return sync.Record{}, fmt.Errorf("products: scan favorite: %w", err)
	}
	parsed, err := uuid.Parse(id)
	if err != nil {
		return sync.Record{}, fmt.Errorf("products: scan favorite: %w", err)
	}
	wire.Id = parsed
	wire.UpdatedAt, wire.DeletedAt = wire.UpdatedAt.UTC(), utcPtr(wire.DeletedAt)
	payload, err := json.Marshal(wire)
	if err != nil {
		return sync.Record{}, fmt.Errorf("products: encode favorite: %w", err)
	}
	return sync.Record{Key: wire.ProductKey, UpdatedAt: wire.UpdatedAt, DeletedAt: wire.DeletedAt, Payload: payload}, nil
}
