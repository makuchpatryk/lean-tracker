package infrastructure

import (
	"context"
	"errors"
	"fmt"

	"github.com/jackc/pgx/v5"

	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// Pool is the part of *pgxpool.Pool the unit of work needs.
type Pool interface {
	BeginTx(ctx context.Context, txOptions pgx.TxOptions) (pgx.Tx, error)
}

// UnitOfWork implements application.UnitOfWork on Postgres.
type UnitOfWork struct{ pool Pool }

// NewUnitOfWork returns a UnitOfWork opening its transactions on pool.
func NewUnitOfWork(pool Pool) *UnitOfWork { return &UnitOfWork{pool: pool} }

var _ application.UnitOfWork = (*UnitOfWork)(nil)

// lockSQL takes the per-user advisory lock until the transaction ends. The first key names sync, so
// the lock cannot collide with the single-key advisory lock of offsync.
const lockSQL = `select pg_advisory_xact_lock(hashtext('lean-tracker/sync'), hashtext($1))`

// Write implements application.UnitOfWork: one read-committed transaction that first takes the user's
// advisory lock. A second push of the same user waits for the first to commit, so server_seq grows in
// commit order and a pull cannot see a later sequence before an earlier one.
func (u *UnitOfWork) Write(ctx context.Context, userID string, fn func(application.Tx) error) (err error) {
	tx, err := u.pool.BeginTx(ctx, pgx.TxOptions{})
	if err != nil {
		return fmt.Errorf("sync: begin write: %w", err)
	}
	defer rollbackUnlessCommitted(ctx, tx, &err)
	if _, err = tx.Exec(ctx, lockSQL, userID); err != nil {
		return fmt.Errorf("sync: lock user: %w", err)
	}
	if err = fn(txWithSavepoints{Querier: NewQuerier(tx), tx: tx}); err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return fmt.Errorf("sync: commit: %w", err)
	}
	return nil
}

// Read implements application.UnitOfWork: a read-only repeatable-read transaction, so every store sees
// the same snapshot.
func (u *UnitOfWork) Read(ctx context.Context, fn func(domain.Querier) error) (err error) {
	tx, err := u.pool.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead, AccessMode: pgx.ReadOnly})
	if err != nil {
		return fmt.Errorf("sync: begin read: %w", err)
	}
	defer rollbackUnlessCommitted(ctx, tx, &err)
	return fn(NewQuerier(tx))
}

// rollbackUnlessCommitted ends a transaction that fn left open: a read, or a write that failed.
func rollbackUnlessCommitted(ctx context.Context, tx pgx.Tx, err *error) {
	if rbErr := tx.Rollback(ctx); rbErr != nil && !errors.Is(rbErr, pgx.ErrTxClosed) && *err == nil {
		*err = fmt.Errorf("sync: rollback: %w", rbErr)
	}
}

// txWithSavepoints is the Tx of a write: the transaction's Querier plus savepoints.
type txWithSavepoints struct {
	domain.Querier
	tx pgx.Tx
}

// Savepoint implements application.Tx with pgx's nested transaction, which is a SAVEPOINT.
func (t txWithSavepoints) Savepoint(ctx context.Context, fn func(domain.Querier) error) error {
	sub, err := t.tx.Begin(ctx)
	if err != nil {
		return fmt.Errorf("sync: savepoint: %w", err)
	}
	if err := fn(NewQuerier(sub)); err != nil {
		if rbErr := sub.Rollback(ctx); rbErr != nil {
			return errors.Join(err, fmt.Errorf("sync: rollback savepoint: %w", rbErr))
		}
		return err
	}
	if err := sub.Commit(ctx); err != nil {
		return fmt.Errorf("sync: release savepoint: %w", err)
	}
	return nil
}
