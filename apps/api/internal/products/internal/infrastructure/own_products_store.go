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

// OwnProductsStore stores the own products of a user for sync (FR-008, FR-013). It holds no state: every
// call runs on the Querier of the transaction or snapshot sync opened. The JSON of a record is the
// contract's SyncOwnProduct. Open Food Facts rows and other users' products are out of its reach.
type OwnProductsStore struct{}

// NewOwnProductsStore returns the store.
func NewOwnProductsStore() *OwnProductsStore { return &OwnProductsStore{} }

var _ sync.Store = (*OwnProductsStore)(nil)
var _ sync.Counter = (*OwnProductsStore)(nil)

// Collection implements sync.Store.
func (*OwnProductsStore) Collection() sync.Collection { return sync.Products }

const ownColumns = `id::text, name, brand, barcode, base_unit,
  kcal_per_100::float8, protein_per_100::float8, fat_per_100::float8, carbs_per_100::float8,
  serving_size::float8, is_shared, updated_at, deleted_at`

// Decode implements sync.Store: it parses a SyncOwnProduct and validates it with the limits of FR-008.
func (*OwnProductsStore) Decode(payload json.RawMessage) (sync.Record, error) {
	var wire openapi.SyncOwnProduct
	if err := json.Unmarshal(payload, &wire); err != nil {
		return sync.Record{}, sync.Reject(sync.CodeValidation, "product is not valid JSON of the contract")
	}
	rec := sync.Record{Key: wire.Id.String(), UpdatedAt: wire.UpdatedAt.UTC(), DeletedAt: utcPtr(wire.DeletedAt), Payload: payload}
	if wire.Id == uuid.Nil {
		rec.Key = ""
		return rec, sync.Reject(sync.CodeValidation, "id is required")
	}
	if wire.UpdatedAt.IsZero() {
		return rec, sync.Reject(sync.CodeValidation, "updated_at is required")
	}
	if err := domain.ValidateOwn(fieldsOfWire(wire)); err != nil {
		return rec, sync.Reject(sync.CodeValidation, err.Error())
	}
	return rec, nil
}

// Stored implements sync.Store: only own products of userID, deleted ones included.
func (*OwnProductsStore) Stored(ctx context.Context, q sync.Querier, userID string, keys []string) (map[string]sync.Record, error) {
	rows, err := q.Query(ctx, `select `+ownColumns+` from public.products
where owner_id = $1 and source = 'own' and id = any($2::uuid[])`, userID, keys)
	if err != nil {
		return nil, fmt.Errorf("products: read stored own products: %w", err)
	}
	defer rows.Close()
	out := make(map[string]sync.Record, len(keys))
	for rows.Next() {
		rec, err := scanOwn(rows)
		if err != nil {
			return nil, err
		}
		out[rec.Key] = rec
	}
	return out, rows.Err()
}

// Count implements sync.Counter: the own products of the user, deleted rows included (SEC1).
func (*OwnProductsStore) Count(ctx context.Context, q sync.Querier, userID string) (int, error) {
	var n int
	if err := q.QueryRow(ctx, `select count(*) from public.products where owner_id = $1 and source = 'own'`, userID).Scan(&n); err != nil {
		return 0, fmt.Errorf("products: count own products: %w", err)
	}
	return n, nil
}

// Put implements sync.Store. The conflict clause only updates an own row of the same user, so an id
// that is an Open Food Facts product or belongs to someone else changes nothing and is refused as
// FORBIDDEN (BR-001, BR-009). A second live product with the same barcode of the owner is refused as
// DUPLICATE_BARCODE (FR-008).
func (*OwnProductsStore) Put(ctx context.Context, q sync.Querier, userID string, rec sync.Record) error {
	var wire openapi.SyncOwnProduct
	if err := json.Unmarshal(rec.Payload, &wire); err != nil {
		return fmt.Errorf("products: put own product: %w", err)
	}
	f := fieldsOfWire(wire)
	changed, err := q.Exec(ctx, `insert into public.products
  (id, source, owner_id, name, brand, barcode, base_unit, kcal_per_100, protein_per_100, fat_per_100,
   carbs_per_100, serving_size, is_shared, manual_fields, updated_at, deleted_at, server_seq)
values ($1::uuid, 'own', $2::uuid, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, '[]', $13, $14, nextval('public.sync_seq'))
on conflict (id) do update set
  name = excluded.name, brand = excluded.brand, barcode = excluded.barcode, base_unit = excluded.base_unit,
  kcal_per_100 = excluded.kcal_per_100, protein_per_100 = excluded.protein_per_100,
  fat_per_100 = excluded.fat_per_100, carbs_per_100 = excluded.carbs_per_100,
  serving_size = excluded.serving_size, is_shared = excluded.is_shared,
  updated_at = excluded.updated_at, deleted_at = excluded.deleted_at, server_seq = excluded.server_seq
where public.products.source = 'own' and public.products.owner_id = excluded.owner_id`,
		rec.Key, userID, f.Name, nullable(f.Brand), nullable(f.Barcode), string(f.BaseUnit), f.Kcal,
		f.Protein, f.Fat, f.Carbs, f.ServingSize, wire.IsShared, rec.UpdatedAt, rec.DeletedAt)
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == codeUniqueViolation && pgErr.ConstraintName == constraintOwnerBarcode {
		return sync.Reject(sync.CodeDuplicateBarcode, "another product of yours has this barcode")
	}
	if err != nil {
		return fmt.Errorf("products: put own product: %w", err)
	}
	if changed == 0 {
		return sync.Reject(sync.CodeForbidden, "product id belongs to someone else")
	}
	return nil
}

// Changes implements sync.Store: own products of userID written after afterSeq, oldest write first.
func (*OwnProductsStore) Changes(ctx context.Context, q sync.Querier, userID string, afterSeq int64, limit int, _ *time.Time) ([]sync.Change, error) {
	rows, err := q.Query(ctx, `select `+ownColumns+`, server_seq from public.products
where owner_id = $1 and source = 'own' and server_seq > $2
order by server_seq
limit $3`, userID, afterSeq, limit)
	if err != nil {
		return nil, fmt.Errorf("products: read own product changes: %w", err)
	}
	defer rows.Close()
	var out []sync.Change
	for rows.Next() {
		var seq int64
		rec, err := scanOwn(rows, &seq)
		if err != nil {
			return nil, err
		}
		out = append(out, sync.Change{Seq: seq, Record: rec})
	}
	return out, rows.Err()
}

func scanOwn(rows sync.Rows, extra ...any) (sync.Record, error) {
	var (
		wire     openapi.SyncOwnProduct
		id, unit string
	)
	dest := append([]any{&id, &wire.Name, &wire.Brand, &wire.Barcode, &unit,
		&wire.KcalPer100, &wire.ProteinPer100, &wire.FatPer100, &wire.CarbsPer100,
		&wire.ServingSize, &wire.IsShared, &wire.UpdatedAt, &wire.DeletedAt}, extra...)
	if err := rows.Scan(dest...); err != nil {
		return sync.Record{}, fmt.Errorf("products: scan own product: %w", err)
	}
	parsed, err := uuid.Parse(id)
	if err != nil {
		return sync.Record{}, fmt.Errorf("products: scan own product: %w", err)
	}
	wire.Id, wire.BaseUnit = parsed, openapi.BaseUnit(unit)
	wire.UpdatedAt, wire.DeletedAt = wire.UpdatedAt.UTC(), utcPtr(wire.DeletedAt)
	payload, err := json.Marshal(wire)
	if err != nil {
		return sync.Record{}, fmt.Errorf("products: encode own product: %w", err)
	}
	return sync.Record{Key: id, UpdatedAt: wire.UpdatedAt, DeletedAt: wire.DeletedAt, Payload: payload}, nil
}

func fieldsOfWire(w openapi.SyncOwnProduct) domain.Fields {
	kcal := w.KcalPer100
	f := domain.Fields{
		Name: w.Name, BaseUnit: domain.BaseUnit(w.BaseUnit), Kcal: &kcal,
		Protein: w.ProteinPer100, Fat: w.FatPer100, Carbs: w.CarbsPer100, ServingSize: w.ServingSize,
	}
	if w.Brand != nil {
		f.Brand = *w.Brand
	}
	if w.Barcode != nil {
		f.Barcode = *w.Barcode
	}
	return f
}

func utcPtr(t *time.Time) *time.Time {
	if t == nil {
		return nil
	}
	u := t.UTC()
	return &u
}
