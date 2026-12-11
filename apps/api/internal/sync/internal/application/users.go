package application

import (
	"context"
	"fmt"

	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

// requireUser returns domain.ErrAccountGone when the user no longer exists.
func requireUser(ctx context.Context, users domain.Users, q domain.Querier, userID string) error {
	exists, err := users.Exists(ctx, q, userID)
	if err != nil {
		return fmt.Errorf("sync: check user: %w", err)
	}
	if !exists {
		return domain.ErrAccountGone
	}
	return nil
}
