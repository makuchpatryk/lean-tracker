package jwtauth

import (
	"encoding/json"
	"log/slog"
	"net/http"
	"strings"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
)

// TokenVerifier checks an access token and returns the user id (the JWT sub) and the sign-in time.
type TokenVerifier interface {
	Verify(token string) (Claims, error)
}

// Middleware lets requests for which isPublic returns true through untouched; every other request needs
// "Authorization: Bearer <jwt>". Failure: 401, WWW-Authenticate: Bearer, JSON {"code":"UNAUTHORIZED","message":...}.
// Success: next runs with requestuser.WithUserID(ctx, sub) and, when the token has one, the sign-in time in
// requestuser.WithAuthTime. Tokens and headers are never logged.
func Middleware(v TokenVerifier, isPublic func(*http.Request) bool, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if isPublic(r) {
			next.ServeHTTP(w, r)
			return
		}
		token, ok := bearerToken(r)
		if !ok {
			unauthorized(w, r)
			return
		}
		claims, err := v.Verify(token)
		if err != nil {
			unauthorized(w, r)
			return
		}
		ctx := requestuser.WithUserID(r.Context(), claims.UserID)
		if !claims.AuthTime.IsZero() {
			ctx = requestuser.WithAuthTime(ctx, claims.AuthTime)
		}
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

func bearerToken(r *http.Request) (string, bool) {
	scheme, token, found := strings.Cut(r.Header.Get("Authorization"), " ")
	token = strings.TrimSpace(token)
	if !found || !strings.EqualFold(scheme, "Bearer") || token == "" {
		return "", false
	}
	return token, true
}

func unauthorized(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("WWW-Authenticate", "Bearer")
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusUnauthorized)
	body := openapi.Error{Code: openapi.ErrorCodeUNAUTHORIZED, Message: "Sign in required."}
	if err := json.NewEncoder(w).Encode(body); err != nil {
		slog.WarnContext(r.Context(), "write 401 body failed", "error", err)
	}
}
