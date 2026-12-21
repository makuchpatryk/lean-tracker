// Package account is the public entry of the account module on the API: deleting the account of the
// caller with all their data (DELETE /v1/account; FR-016, BR-016, BR-017).
package account

import (
	"example.com/lean-tracker/apps/api/internal/account/internal/application"
	"example.com/lean-tracker/apps/api/internal/account/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/account/internal/transport"
	"example.com/lean-tracker/apps/api/internal/kernel/clock"
)

// AccountHandler implements the account route of the generated strict server. It is not called Handler
// because cmd/api embeds every module's handler in one struct, and two embedded fields cannot share a name.
type AccountHandler = transport.Handler

// DB is what the module needs from the database; *pgxpool.Pool satisfies it.
type DB = infrastructure.DB

// AuthAdmin deletes users at the auth provider.
type AuthAdmin = application.AuthAdmin

// NewAuthAdmin builds the admin adapter of the auth provider (AUTH_PROVIDER) for the admin API at
// adminURL; an unknown provider is an error. cmd/api creates it from the configuration and passes it to
// New: Go's internal/ rule hides the infrastructure package from cmd/api (ARCHITECTURE AD11). The key is
// a secret and is never logged.
func NewAuthAdmin(provider, adminURL, adminKey string) (AuthAdmin, error) {
	return infrastructure.NewAuthAdmin(provider, adminURL, adminKey)
}

// New builds the module from a database handle, the auth admin adapter and the clock that judges how recent
// the user's sign-in is.
func New(db DB, auth AuthAdmin, clk clock.Clock) *AccountHandler {
	return transport.NewHandler(application.NewDeleteAccount(infrastructure.NewUserData(db), auth, clk))
}
