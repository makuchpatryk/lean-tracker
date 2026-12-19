// Package infrastructure adapts the products ports to Postgres and to live Open Food Facts. It holds the
// only SQL of the module. Every user-facing query carries the visibility filter of BR-001 and BR-009:
// deleted_at is null and an own product of the caller or a shared one. Open Food Facts products are not
// stored (AD13).
package infrastructure

import (
	"context"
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
	// ILIKE scans every own product (Q26).
	defaultSearchTimeout = 3 * time.Second

	// Postgres error codes.
	codeUniqueViolation = "23505"
	codeQueryCanceled   = "57014"

	constraintOwnerBarcode = "products_owner_barcode_live_key"
)

// DB is the part of the connection pool the repository needs; *pgxpool.Pool satisfies it.
type DB interface {
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
	Exec(ctx context.Context, sql string, arguments ...any) (pgconn.CommandTag, error)
	Begin(ctx context.Context) (pgx.Tx, error)
}

// Repository implements the application Repository on public.products.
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
  serving_size::float8, is_shared, updated_at, deleted_at`

// visible is the filter every user-facing query carries; $1 is the caller's user id.
const visible = `deleted_at is null and source = 'own' and (owner_id = $1::uuid or is_shared)`

// scanProduct reads one row selected with columns.
func scanProduct(row pgx.Row) (domain.Product, error) {
	var (
		p                        domain.Product
		source, unit             string
		owner, name, brand, code *string
		kcal, serving            *float64
	)
	err := row.Scan(&p.ID, &source, &owner, &name, &brand, &code, &unit, &kcal,
		&p.Fields.Protein, &p.Fields.Fat, &p.Fields.Carbs, &serving, &p.IsShared, &p.UpdatedAt, &p.DeletedAt)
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

// One statement ranks own, then shared with CASE (Q9); the GIN trigram index serves the ILIKE.
var searchSQL = `select ` + columns + `
from public.products
where ` + visible + ` and name ilike $2
order by case when owner_id = $1::uuid then 0 else 1 end, length(name), name
limit ` + strconv.Itoa(limits.SearchResultLimit)

// Search returns at most 30 visible own and shared products whose name contains query. When the statement runs past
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

// products_own_barcode_idx serves the lookup.
const byBarcodeSQL = `select ` + columns + ` from public.products
where ` + visible + ` and barcode = $2`

// ByBarcode returns the visible live own and shared products with that barcode.
func (r *Repository) ByBarcode(ctx context.Context, userID, barcode string) ([]domain.Product, error) {
	rows, err := r.db.Query(ctx, byBarcodeSQL, userID, barcode)
	if err != nil {
		return nil, err
	}
	return collect(rows)
}

func isCode(err error, code string) bool {
	var pgErr *pgconn.PgError
	return errors.As(err, &pgErr) && pgErr.Code == code
}
