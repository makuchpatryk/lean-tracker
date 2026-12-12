package infrastructure

import (
	"context"

	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// Users implements domain.Users on public.users: a user exists while the account is not deleted (AD19).
type Users struct{}

// NewUsers returns the adapter. It holds no state: it runs on the Querier of the request's transaction.
func NewUsers() Users { return Users{} }

var _ domain.Users = Users{}

// Exists implements domain.Users.
func (Users) Exists(ctx context.Context, q domain.Querier, userID string) (bool, error) {
	var exists bool
	err := q.QueryRow(ctx, `select exists (select 1 from public.users where id = $1::uuid and deleted_at is null)`, userID).Scan(&exists)
	return exists, err
}
