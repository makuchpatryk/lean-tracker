// Package requestuser carries the authenticated user id through a request context, so a module's
// transport layer can read it without importing platform/ (ARCHITECTURE AD8).
package requestuser

import (
	"context"
	"time"
)

type contextKey struct{}

type authTimeKey struct{}

// WithUserID returns a context holding the authenticated user's id (the JWT sub).
func WithUserID(ctx context.Context, userID string) context.Context {
	return context.WithValue(ctx, contextKey{}, userID)
}

// UserID returns the authenticated user's id, or false when the request carries none.
func UserID(ctx context.Context) (string, bool) {
	userID, ok := ctx.Value(contextKey{}).(string)
	return userID, ok && userID != ""
}

// WithAuthTime returns a context holding when the user last signed in (the `auth_time` of the token, or the
// newest `amr` timestamp). Account deletion asks for a recent sign-in with it (SEC3, FR-016).
func WithAuthTime(ctx context.Context, at time.Time) context.Context {
	return context.WithValue(ctx, authTimeKey{}, at)
}

// AuthTime returns the time of the user's last sign-in, or false when the token carried none.
func AuthTime(ctx context.Context) (time.Time, bool) {
	at, ok := ctx.Value(authTimeKey{}).(time.Time)
	return at, ok && !at.IsZero()
}
