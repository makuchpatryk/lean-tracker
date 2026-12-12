// Package userregistry keeps public.users, the API's own list of users (AD19). The auth provider owns
// sign-in; this table anchors the user's rows and remembers deleted accounts, so the schema does not
// depend on the provider's tables and a still-valid token of a deleted account is refused everywhere.
package userregistry

import (
	"context"
	"encoding/json"
	"fmt"
	"log/slog"
	"net/http"

	"github.com/jackc/pgx/v5"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
)

// DB is what the registry needs from the database; *pgxpool.Pool satisfies it.
type DB interface {
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

// Registry implements Users on Postgres.
type Registry struct{ db DB }

// New returns the registry.
func New(db DB) *Registry { return &Registry{db: db} }

// Users records the users the API sees and tells whether their account is still active.
type Users interface {
	// Ensure creates the user's row when it is missing and reports whether the account is active
	// (not deleted).
	Ensure(ctx context.Context, userID string) (active bool, err error)
}

var _ Users = (*Registry)(nil)

// Ensure implements Users in one statement. The no-op update makes the conflict branch return the row,
// so two first requests of the same user at once both succeed and read the same answer.
func (r *Registry) Ensure(ctx context.Context, userID string) (bool, error) {
	var active bool
	err := r.db.QueryRow(ctx, `insert into public.users (id) values ($1::uuid)
	  on conflict (id) do update set id = excluded.id
	  returning deleted_at is null`, userID).Scan(&active)
	if err != nil {
		return false, fmt.Errorf("userregistry: ensure user: %w", err)
	}
	return active, nil
}

// Middleware runs after the JWT gate. A request with a user id in its context records the user; a
// deleted account answers 401 ACCOUNT_DELETED, so the client wipes its local data (FR-016), unless
// allowDeleted returns true for the request (finishing a half-done account deletion). A database error
// answers 500, never 401, so the client does not sign the user out. A request without a user id (a
// public route) goes through without a query.
func Middleware(users Users, allowDeleted func(*http.Request) bool, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		userID, ok := requestuser.UserID(r.Context())
		if !ok {
			next.ServeHTTP(w, r)
			return
		}
		active, err := users.Ensure(r.Context(), userID)
		if err != nil {
			slog.ErrorContext(r.Context(), "request failed", "error", err)
			writeError(w, r, http.StatusInternalServerError, openapi.Error{Code: openapi.ErrorCodeINTERNALERROR, Message: "Unexpected error."})
			return
		}
		if !active && !allowDeleted(r) {
			writeError(w, r, http.StatusUnauthorized, openapi.Error{Code: openapi.ErrorCodeACCOUNTDELETED, Message: "The account was deleted."})
			return
		}
		next.ServeHTTP(w, r)
	})
}

func writeError(w http.ResponseWriter, r *http.Request, status int, body openapi.Error) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(body); err != nil {
		slog.WarnContext(r.Context(), "write error body failed", "error", err)
	}
}
