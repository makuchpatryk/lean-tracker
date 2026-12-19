// Package infrastructure holds the Postgres and Auth adapters of the account module.
package infrastructure

import (
	"context"
	"errors"
	"fmt"

	"github.com/jackc/pgx/v5"

	"example.com/lean-tracker/apps/api/internal/account/internal/application"
)

// DB is what the repository needs from the database; *pgxpool.Pool satisfies it.
type DB interface {
	Begin(ctx context.Context) (pgx.Tx, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

// UserData implements application.UserData on Postgres.
type UserData struct{ db DB }

// NewUserData returns the repository.
func NewUserData(db DB) *UserData { return &UserData{db: db} }

var _ application.UserData = (*UserData)(nil)

// syncLockSQL takes the per-user advisory lock that every sync push holds for its whole transaction
// (the same keys as lockSQL in sync/internal/infrastructure; account does not import sync, AD3). A push
// that is running finishes before the rows go, and a push that starts later waits and then finds the
// account deleted, so no push can leave rows behind a deletion (BR-016).
const syncLockSQL = `select pg_advisory_xact_lock(hashtext('lean-tracker/sync'), hashtext($1))`

// deletes lists every table that holds a user's rows with its owner column. Own products go with the
// rest, shared ones too: a deleted account leaves nothing behind (BR-016). Open Food Facts rows have
// no owner and stay. The row in public.users is not deleted: it stays as a tombstone (AD19), so a token
// that is still valid cannot bring the account back.
var deletes = []string{
	`delete from public.products where owner_id = $1::uuid`,
	`delete from public.diary_entries where user_id = $1::uuid`,
	`delete from public.favorites where user_id = $1::uuid`,
	`delete from public.recents where user_id = $1::uuid`,
	`delete from public.meals where user_id = $1::uuid`,
	`delete from public.user_settings where user_id = $1::uuid`,
}

// tombstoneSQL marks the account deleted. A repeated deletion keeps the first time; the insert covers
// a user the registry has not seen yet.
const tombstoneSQL = `insert into public.users (id, deleted_at) values ($1::uuid, now())
  on conflict (id) do update set deleted_at = coalesce(public.users.deleted_at, excluded.deleted_at)`

// IsDeleted implements application.UserData. A user the registry has not seen is not deleted.
func (u *UserData) IsDeleted(ctx context.Context, userID string) (bool, error) {
	var deleted bool
	err := u.db.QueryRow(ctx, `select deleted_at is not null from public.users where id = $1::uuid`, userID).Scan(&deleted)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, nil
	}
	if err != nil {
		return false, fmt.Errorf("read account state: %w", err)
	}
	return deleted, nil
}

// DeleteAll implements application.UserData: the lock, every delete and the tombstone run in one
// transaction.
func (u *UserData) DeleteAll(ctx context.Context, userID string) (err error) {
	tx, err := u.db.Begin(ctx)
	if err != nil {
		return fmt.Errorf("begin: %w", err)
	}
	defer func() {
		if err != nil {
			_ = tx.Rollback(ctx)
		}
	}()
	if _, err = tx.Exec(ctx, syncLockSQL, userID); err != nil {
		return fmt.Errorf("lock user: %w", err)
	}
	for _, statement := range deletes {
		if _, err = tx.Exec(ctx, statement, userID); err != nil {
			return fmt.Errorf("delete rows: %w", err)
		}
	}
	if _, err = tx.Exec(ctx, tombstoneSQL, userID); err != nil {
		return fmt.Errorf("mark account deleted: %w", err)
	}
	if err = tx.Commit(ctx); err != nil {
		return fmt.Errorf("commit: %w", err)
	}
	return nil
}
