// Package application holds the use cases of the account module.
package application

import (
	"context"
	"fmt"

	"example.com/lean-tracker/apps/api/internal/account/internal/domain"
)

// UserData removes the rows a user owns.
type UserData interface {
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
	data UserData
	auth AuthAdmin
}

// NewDeleteAccount returns the use case.
func NewDeleteAccount(data UserData, auth AuthAdmin) *DeleteAccount {
	return &DeleteAccount{data: data, auth: auth}
}

// Execute deletes the rows first, then the Auth user. The order makes a half-done deletion repeatable:
// when Auth fails the user can still sign in and ask again (the API keeps this call open to a deleted
// account), and the repeat finds nothing to delete and finishes Auth. The other order would leave rows
// nobody can reach or delete.
func (d *DeleteAccount) Execute(ctx context.Context, userID string) error {
	if err := d.data.DeleteAll(ctx, userID); err != nil {
		return fmt.Errorf("account: delete rows: %w", err)
	}
	if err := d.auth.DeleteUser(ctx, userID); err != nil {
		return fmt.Errorf("%w: %w", domain.ErrAuthDeleteFailed, err)
	}
	return nil
}
