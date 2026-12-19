// Package application holds the use cases of the account module.
package application

import (
	"context"
	"fmt"
	"time"

	"example.com/lean-tracker/apps/api/internal/account/internal/domain"
	"example.com/lean-tracker/apps/api/internal/kernel/clock"
)

// UserData removes the rows a user owns.
type UserData interface {
	// IsDeleted reports whether the account is already marked deleted: a deletion that stopped half way.
	IsDeleted(ctx context.Context, userID string) (bool, error)
	// DeleteAll removes every row of the user and marks the account deleted, in one transaction. No rows
	// left and an account already marked are not errors.
	DeleteAll(ctx context.Context, userID string) error
}

// AuthAdmin removes users from the Auth service.
type AuthAdmin interface {
	// DeleteUser removes the Auth user. A user that does not exist is not an error.
	DeleteUser(ctx context.Context, userID string) error
}

// DeleteAccount deletes the account of a user at once and for good (FR-016, BR-016, BR-017).
type DeleteAccount struct {
	data  UserData
	auth  AuthAdmin
	clock clock.Clock
}

// NewDeleteAccount returns the use case.
func NewDeleteAccount(data UserData, auth AuthAdmin, clk clock.Clock) *DeleteAccount {
	return &DeleteAccount{data: data, auth: auth, clock: clk}
}

// Execute deletes the rows first, then the Auth user. The order makes a half-done deletion repeatable:
// when Auth fails the user can still sign in and ask again (the API keeps this call open to a deleted
// account), and the repeat finds nothing to delete and finishes Auth. The other order would leave rows
// nobody can reach or delete.
//
// signedInAt is when the user last signed in (zero when the token says nothing). A live account is deleted
// only after a sign-in of the last domain.ReauthWindow, so a stolen access token cannot erase it (SEC3,
// FR-016); a missing time is refused as well. An account already marked deleted skips the check, because
// the call only finishes what a fresh sign-in started.
func (d *DeleteAccount) Execute(ctx context.Context, userID string, signedInAt time.Time) error {
	deleted, err := d.data.IsDeleted(ctx, userID)
	if err != nil {
		return fmt.Errorf("account: read account state: %w", err)
	}
	if !deleted && (signedInAt.IsZero() || d.clock.Now().Sub(signedInAt) > domain.ReauthWindow) {
		return domain.ErrReauthRequired
	}
	if err := d.data.DeleteAll(ctx, userID); err != nil {
		return fmt.Errorf("account: delete rows: %w", err)
	}
	if err := d.auth.DeleteUser(ctx, userID); err != nil {
		return fmt.Errorf("%w: %w", domain.ErrAuthDeleteFailed, err)
	}
	return nil
}
