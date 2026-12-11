// Package infrastructure adapts the sync ports to Postgres: the unit of work (a transaction with a
// per-user advisory lock) and the Querier handed to the collection stores.
package infrastructure

import (
	"context"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"

	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// PgxDB is the part of a pgx pool or transaction the Querier adapter needs.
type PgxDB interface {
	Exec(ctx context.Context, sql string, arguments ...any) (pgconn.CommandTag, error)
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

type querier struct{ db PgxDB }

// NewQuerier returns the pgx-free Querier the stores use, running on db. Errors pass through as pgx
// returns them, so a store can read the SQLSTATE of a *pgconn.PgError.
func NewQuerier(db PgxDB) domain.Querier { return querier{db: db} }

func (q querier) Exec(ctx context.Context, sql string, args ...any) (int64, error) {
	tag, err := q.db.Exec(ctx, sql, args...)
	if err != nil {
		return 0, err
	}
	return tag.RowsAffected(), nil
}

func (q querier) Query(ctx context.Context, sql string, args ...any) (domain.Rows, error) {
	rows, err := q.db.Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	return rows, nil
}

func (q querier) QueryRow(ctx context.Context, sql string, args ...any) domain.Row {
	return q.db.QueryRow(ctx, sql, args...)
}
