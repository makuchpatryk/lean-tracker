package infrastructure

import (
	"context"

	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// Users implements domain.Users on auth.users.
type Users struct{}

// NewUsers returns the adapter. It holds no state: it runs on the Querier of the request's transaction.
func NewUsers() Users { return Users{} }

var _ domain.Users = Users{}

// Exists implements domain.Users.
func (Users) Exists(ctx context.Context, q domain.Querier, userID string) (bool, error) {
	var exists bool
	err := q.QueryRow(ctx, `select exists (select 1 from auth.users where id = $1::uuid)`, userID).Scan(&exists)
	return exists, err
}
