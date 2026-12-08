// Package infrastructure adapts the products ports to Postgres and to the Open Food Facts dump file.
// It holds the only SQL of the module. Every user-facing query carries the visibility filter of
// BR-001 and BR-009: deleted_at is null and (owner_id = caller or a shared own product or an OFF row).
package infrastructure

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

const (
	// defaultSearchTimeout bounds a name search: for a 2-letter query the trigram index cannot help and
	// ILIKE scans every OFF row (Q26).
	defaultSearchTimeout = 3 * time.Second

	// Postgres error codes.
	codeUniqueViolation = "23505"
	codeQueryCanceled   = "57014"

	constraintOwnerBarcode = "products_owner_barcode_live_key"
	constraintPrimaryKey   = "products_pkey"
)

// DB is the part of the connection pool the repository needs; *pgxpool.Pool satisfies it.
type DB interface {
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
	Exec(ctx context.Context, sql string, arguments ...any) (pgconn.CommandTag, error)
	Begin(ctx context.Context) (pgx.Tx, error)
}

// Repository implements the application Repository and SyncStore on public.products.
type Repository struct {
	db            DB
	searchTimeout time.Duration
}

// NewRepository returns a Repository running its statements on db.
func NewRepository(db DB) *Repository {
	return &Repository{db: db, searchTimeout: defaultSearchTimeout}
}

// WithSearchTimeout returns the repository with another name-search time limit; tests use a tiny one.
func (r *Repository) WithSearchTimeout(d time.Duration) *Repository {
	r.searchTimeout = d
	return r
}

// columns are listed explicitly, never select *. Ids are cast to text so they scan into strings.
const columns = `id::text, source, owner_id::text, name, brand, barcode, base_unit,
  kcal_per_100::float8, protein_per_100::float8, fat_per_100::float8, carbs_per_100::float8,
  serving_size::float8, is_shared, manual_fields, updated_at, deleted_at`

// visible is the filter every user-facing query carries; $1 is the caller's user id.
const visible = `deleted_at is null and (owner_id = $1::uuid or (source = 'own' and is_shared) or source = 'off')`

// scanProduct reads one row selected with columns.
func scanProduct(row pgx.Row) (domain.Product, error) {
	var (
		p                        domain.Product
		source, unit             string
		owner, name, brand, code *string
		kcal, serving            *float64
		manual                   []byte
	)
	err := row.Scan(&p.ID, &source, &owner, &name, &brand, &code, &unit, &kcal,
		&p.Fields.Protein, &p.Fields.Fat, &p.Fields.Carbs, &serving, &p.IsShared, &manual, &p.UpdatedAt, &p.DeletedAt)
	if err != nil {
		return domain.Product{}, err
	}
	p.Source = domain.Source(source)
	p.Fields.BaseUnit = domain.BaseUnit(unit)
	p.OwnerID = deref(owner)
	p.Fields.Name = deref(name)
	p.Fields.Brand = deref(brand)
	p.Fields.Barcode = deref(code)
	p.Fields.Kcal = kcal
	p.Fields.ServingSize = serving
	if err := json.Unmarshal(manual, &p.ManualFields); err != nil {
		return domain.Product{}, fmt.Errorf("products: manual_fields of %s: %w", p.ID, err)
	}
	return p, nil
}

func deref(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}

// nullable maps the empty string to NULL.
func nullable(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}

func collect(rows pgx.Rows) ([]domain.Product, error) {
	defer rows.Close()
	var out []domain.Product
	for rows.Next() {
		p, err := scanProduct(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, p)
	}
	return out, rows.Err()
}

// escapeLike makes a user query literal inside ILIKE: %, _ and \ lose their meaning.
func escapeLike(q string) string {
	return strings.NewReplacer(`\`, `\\`, `%`, `\%`, `_`, `\_`).Replace(q)
}

// One statement ranks own, shared, then OFF with CASE (Q9); the GIN trigram index serves the ILIKE.
var searchSQL = `select ` + columns + `
from public.products
where ` + visible + ` and name ilike $2
order by case when owner_id = $1::uuid then 0 when source = 'own' then 1 else 2 end, length(name), name
limit ` + strconv.Itoa(limits.SearchResultLimit)

// Search returns at most 30 visible products whose name contains query. When the statement runs past
// the search timeout it logs the event and returns an empty list (Q26).
func (r *Repository) Search(ctx context.Context, userID, query string) ([]domain.Product, error) {
	tx, err := r.db.Begin(ctx)
	if err != nil {
		return nil, err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	// set_config(..., true) is SET LOCAL: the timeout ends with this transaction.
	if _, err := tx.Exec(ctx, `select set_config('statement_timeout', $1, true)`, fmt.Sprint(r.searchTimeout.Milliseconds())); err != nil {
		return nil, err
	}
	rows, err := tx.Query(ctx, searchSQL, userID, "%"+escapeLike(query)+"%")
	var found []domain.Product
	if err == nil {
		found, err = collect(rows)
	}
	if isCode(err, codeQueryCanceled) {
		// The query text is never logged: it is what the user typed.
		slog.WarnContext(ctx, "products: search timed out", "timeout", r.searchTimeout)
		return []domain.Product{}, nil
	}
	if err != nil {
		return nil, err
	}
	return found, nil
}

// Own and shared products use products_own_barcode_idx, OFF rows the unique index of 0006.
const byBarcodeSQL = `(select ` + columns + ` from public.products
  where source = 'off' and barcode = $2 and deleted_at is null)
union all
(select ` + columns + ` from public.products
  where source = 'own' and barcode = $2 and deleted_at is null and (owner_id = $1::uuid or is_shared))`

// ByBarcode returns the visible live products with that barcode.
func (r *Repository) ByBarcode(ctx context.Context, userID, barcode string) ([]domain.Product, error) {
	rows, err := r.db.Query(ctx, byBarcodeSQL, userID, barcode)
	if err != nil {
		return nil, err
	}
	return collect(rows)
}

const getSQL = `select ` + columns + ` from public.products where ` + visible + ` and id = $2::uuid`

// Get returns the live product with that id if userID may see it.
func (r *Repository) Get(ctx context.Context, userID, id string) (domain.Product, error) {
	p, err := scanProduct(r.db.QueryRow(ctx, getSQL, userID, id))
	if errors.Is(err, pgx.ErrNoRows) {
		return domain.Product{}, domain.ErrNotFound
	}
	return p, err
}

const insertSQL = `insert into public.products
  (id, source, owner_id, name, brand, barcode, base_unit, kcal_per_100, protein_per_100, fat_per_100,
   carbs_per_100, serving_size, is_shared, manual_fields, updated_at)
values ($1::uuid, 'own', $2::uuid, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, '[]', $13)`

// Create inserts an own product.
func (r *Repository) Create(ctx context.Context, p domain.Product) error {
	_, err := r.db.Exec(ctx, insertSQL, p.ID, p.OwnerID, p.Fields.Name, nullable(p.Fields.Brand),
		nullable(p.Fields.Barcode), string(p.Fields.BaseUnit), p.Fields.Kcal, p.Fields.Protein,
		p.Fields.Fat, p.Fields.Carbs, p.Fields.ServingSize, p.IsShared, p.UpdatedAt)
	return mapWriteError(err)
}

const updateSQL = `update public.products set
  name = $3, brand = $4, barcode = $5, base_unit = $6, kcal_per_100 = $7, protein_per_100 = $8,
  fat_per_100 = $9, carbs_per_100 = $10, serving_size = $11, is_shared = $12, updated_at = $13
where id = $1::uuid and owner_id = $2::uuid and source = 'own' and deleted_at is null`

// Update replaces the data of an own product of p.OwnerID.
func (r *Repository) Update(ctx context.Context, p domain.Product) error {
	tag, err := r.db.Exec(ctx, updateSQL, p.ID, p.OwnerID, p.Fields.Name, nullable(p.Fields.Brand),
		nullable(p.Fields.Barcode), string(p.Fields.BaseUnit), p.Fields.Kcal, p.Fields.Protein,
		p.Fields.Fat, p.Fields.Carbs, p.Fields.ServingSize, p.IsShared, p.UpdatedAt)
	if err != nil {
		return mapWriteError(err)
	}
	if tag.RowsAffected() == 0 {
		return domain.ErrNotFound
	}
	return nil
}

const softDeleteSQL = `update public.products set deleted_at = $3, updated_at = $3
where id = $2::uuid and owner_id = $1::uuid and source = 'own' and deleted_at is null`

// SoftDelete marks userID's own product deleted.
func (r *Repository) SoftDelete(ctx context.Context, userID, id string, at time.Time) error {
	tag, err := r.db.Exec(ctx, softDeleteSQL, userID, id, at)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return domain.ErrNotFound
	}
	return nil
}

func mapWriteError(err error) error {
	var pgErr *pgconn.PgError
	if !errors.As(err, &pgErr) || pgErr.Code != codeUniqueViolation {
		return err
	}
	switch pgErr.ConstraintName {
	case constraintOwnerBarcode:
		return domain.ErrDuplicateBarcode
	case constraintPrimaryKey:
		return domain.ErrIDTaken
	}
	return err
}

func isCode(err error, code string) bool {
	var pgErr *pgconn.PgError
	return errors.As(err, &pgErr) && pgErr.Code == code
}

// OFFByBarcodes returns the stored OFF products, hidden ones too. It selects by the id derived from
// the barcode, which is the primary key, so no scan of the table is needed.
func (r *Repository) OFFByBarcodes(ctx context.Context, barcodes []string) (map[string]domain.Product, error) {
	ids := make([]string, len(barcodes))
	for i, code := range barcodes {
		ids[i] = domain.OFFID(code)
	}
	rows, err := r.db.Query(ctx, `select `+columns+` from public.products where source = 'off' and id = any($1::uuid[])`, ids)
	if err != nil {
		return nil, err
	}
	found, err := collect(rows)
	if err != nil {
		return nil, err
	}
	byCode := make(map[string]domain.Product, len(found))
	for _, p := range found {
		byCode[p.Fields.Barcode] = p
	}
	return byCode, nil
}

// An OFF product's id never changes (OFFID), so the id is the conflict target; the where clause keeps
// an own product from ever being overwritten.
const upsertOFFSQL = `insert into public.products
  (id, source, owner_id, name, brand, barcode, base_unit, kcal_per_100, protein_per_100, fat_per_100,
   carbs_per_100, serving_size, is_shared, manual_fields, updated_at, deleted_at)
values ($1::uuid, 'off', null, $2, $3, $4, $5, $6, $7, $8, $9, $10, false, $11::jsonb, $12, $13)
on conflict (id) do update set
  name = excluded.name, brand = excluded.brand, barcode = excluded.barcode, base_unit = excluded.base_unit,
  kcal_per_100 = excluded.kcal_per_100, protein_per_100 = excluded.protein_per_100,
  fat_per_100 = excluded.fat_per_100, carbs_per_100 = excluded.carbs_per_100,
  serving_size = excluded.serving_size, manual_fields = excluded.manual_fields,
  updated_at = excluded.updated_at, deleted_at = excluded.deleted_at
where public.products.source = 'off'`

// SaveOFF upserts OFF products by id: the statements of one call run pipelined in one transaction.
func (r *Repository) SaveOFF(ctx context.Context, products []domain.Product) error {
	tx, err := r.db.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	batch := &pgx.Batch{}
	for _, p := range products {
		manual, err := json.Marshal(nonNil(p.ManualFields))
		if err != nil {
			return err
		}
		batch.Queue(upsertOFFSQL, p.ID, nullable(p.Fields.Name), nullable(p.Fields.Brand), p.Fields.Barcode,
			string(p.Fields.BaseUnit), p.Fields.Kcal, p.Fields.Protein, p.Fields.Fat, p.Fields.Carbs,
			p.Fields.ServingSize, string(manual), p.UpdatedAt, p.DeletedAt)
	}
	results := tx.SendBatch(ctx, batch)
	for range products {
		if _, err := results.Exec(); err != nil {
			_ = results.Close()
			return err
		}
	}
	if err := results.Close(); err != nil {
		return err
	}
	return tx.Commit(ctx)
}

func nonNil(fields []domain.Field) []domain.Field {
	if fields == nil {
		return []domain.Field{}
	}
	return fields
}

// HideUnseenOFF hides live OFF products that the last sync did not stamp.
func (r *Repository) HideUnseenOFF(ctx context.Context, cutoff, at time.Time) (int, error) {
	tag, err := r.db.Exec(ctx, `update public.products set deleted_at = $2
where source = 'off' and deleted_at is null and updated_at < $1`, cutoff, at)
	if err != nil {
		return 0, err
	}
	return int(tag.RowsAffected()), nil
}

// EachIncompleteOFF streams the OFF products without a name or kcal, ordered by barcode.
func (r *Repository) EachIncompleteOFF(ctx context.Context, fn func(domain.Product) error) error {
	rows, err := r.db.Query(ctx, `select `+columns+` from public.products
where source = 'off' and (name is null or kcal_per_100 is null) order by barcode`)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		p, err := scanProduct(rows)
		if err != nil {
			return err
		}
		if err := fn(p); err != nil {
			return err
		}
	}
	return rows.Err()
}
