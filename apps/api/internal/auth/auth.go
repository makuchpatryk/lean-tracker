// Package auth is the public entry of the auth module on the API: sign-up, sign-in, social sign-in, password
// reset, refresh and sign-out (/v1/auth/*; FR-001). The phone never talks to the auth provider itself (AD22).
package auth

import (
	"fmt"
	"net/http"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/auth/internal/infrastructure/gotrue"
	"example.com/lean-tracker/apps/api/internal/auth/internal/transport"
)

// AuthHandler implements the auth routes of the generated strict server. It is not called Handler because
// cmd/api embeds every module's handler in one struct, and two embedded fields cannot share a name.
type AuthHandler = transport.Handler

// Store is what the module needs from the shared Redis: it counts the sign-in attempts and keeps the started
// sign-ins. *ratelimit.Limiter satisfies it.
type Store interface {
	application.LoginLimiter
	infrastructure.KeyValues
}

// providerSupabase is the AUTH_PROVIDER value of Supabase Auth (GoTrue).
const providerSupabase = "supabase"

// New builds the module for the auth provider named by AUTH_PROVIDER, whose API is at baseURL. An unknown
// provider is an error, so the API does not start with it; a new one is a new adapter and a new case here
// (AD19). secretKey is a secret and is never logged.
func New(provider, baseURL, secretKey string, store Store) (*AuthHandler, error) {
	if provider != providerSupabase {
		return nil, fmt.Errorf("auth: AUTH_PROVIDER is not supported (supported: %s)", providerSupabase)
	}
	identity := gotrue.New(baseURL, secretKey)
	started := infrastructure.NewPKCEStore(store)
	return transport.NewHandler(transport.UseCases{
		SignUp:       application.NewSignUp(identity, started),
		SignIn:       application.NewSignIn(identity, store),
		StartOAuth:   application.NewStartOAuth(identity, started),
		Exchange:     application.NewExchange(identity, started),
		Refresh:      application.NewRefresh(identity),
		RequestReset: application.NewRequestReset(identity, started),
		SetPassword:  application.NewSetPassword(identity),
		SignOut:      application.NewSignOut(identity),
	}), nil
}

// WithCaller must wrap the API handler: it gives the auth routes the address and the access token of the
// request.
func WithCaller(next http.Handler) http.Handler { return transport.WithCaller(next) }
