// Package infrastructure holds the Postgres and Auth adapters of the account module.
package infrastructure

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5"

	"example.com/lean-tracker/apps/api/internal/account/internal/application"
)

// DB is what the repository needs from the database; *pgxpool.Pool satisfies it.
type DB interface {
	Begin(ctx context.Context) (pgx.Tx, error)
}

// UserData implements application.UserData on Postgres.
type UserData struct{ db DB }

// NewUserData returns the repository.
func NewUserData(db DB) *UserData { return &UserData{db: db} }

var _ application.UserData = (*UserData)(nil)

// deletes lists every table that holds a user's rows with its owner column. Own products go with the
// rest, shared ones too: a deleted account leaves nothing behind (BR-016). Open Food Facts rows have
// no owner and stay. The tables also cascade from auth.users, so a row written by a push that races
// this deletion disappears with the Auth user; the explicit deletes make the rows go first, so a
// failure of the Auth call leaves an account with no data, not the other way round.
var deletes = []string{
	`delete from public.products where owner_id = $1::uuid`,
	`delete from public.diary_entries where user_id = $1::uuid`,
	`delete from public.favorites where user_id = $1::uuid`,
	`delete from public.recents where user_id = $1::uuid`,
	`delete from public.user_settings where user_id = $1::uuid`,
}

// DeleteAll implements application.UserData: every delete runs in one transaction.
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
	for _, statement := range deletes {
		if _, err = tx.Exec(ctx, statement, userID); err != nil {
			return fmt.Errorf("delete rows: %w", err)
		}
	}
	if err = tx.Commit(ctx); err != nil {
		return fmt.Errorf("commit: %w", err)
	}
	return nil
}
