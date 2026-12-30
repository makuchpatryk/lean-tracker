package httpapi

import (
	"encoding/json"
	"log/slog"
	"net/http"
	"strings"

	"example.com/lean-tracker/apps/api/gen/openapi"
	"example.com/lean-tracker/apps/api/kernel/limits"
	"example.com/lean-tracker/apps/api/platform/jwtauth"
	"example.com/lean-tracker/apps/api/platform/observability"
	"example.com/lean-tracker/apps/api/platform/userregistry"
)

// publicRoutes need no token: health, and the auth routes a signed-out phone calls (AD22). They are exact, so
// a new route under /v1/auth stays closed until it is listed here. They equal the operations with
// `security: []` in the contract; a test holds them together.
var publicRoutes = map[string]bool{
	"GET /v1/health":            true,
	"POST /v1/auth/sign-up":     true,
	"POST /v1/auth/sign-in":     true,
	"POST /v1/auth/oauth/start": true,
	"POST /v1/auth/exchange":    true,
	"POST /v1/auth/refresh":     true,
	"POST /v1/auth/reset":       true,
}

func isPublic(r *http.Request) bool { return publicRoutes[r.Method+" "+r.URL.Path] }

// unmatchedRoute stands in the access log for a path the contract does not have; the path itself is not logged.
const unmatchedRoute = "unmatched"

// NewHandler returns the API handler. The access log and the panic recovery are the outermost layer, so a
// request refused by a later one is logged too (AD23). The JWT gate wraps the whole mux, so every request except
// publicRoutes needs a valid token (NFR-004): unknown paths answer 401 without one and 404 with one.
// Right behind it the user registry records the user and refuses a deleted account with 401
// ACCOUNT_DELETED on every route but DELETE /v1/account, which finishes a half-done deletion (FR-016).
// A body the generated server cannot decode and a handler error answer with the contract's JSON error,
// never the default text/plain.
func NewHandler(v jwtauth.TokenVerifier, users userregistry.Users, api openapi.StrictServerInterface) http.Handler {
	mux := http.NewServeMux()
	strict := openapi.NewStrictHandlerWithOptions(api, nil, openapi.StrictHTTPServerOptions{
		RequestErrorHandlerFunc:  badRequest,
		ResponseErrorHandlerFunc: internalError,
	})
	openapi.HandlerWithOptions(strict, openapi.StdHTTPServerOptions{BaseRouter: mux})
	isAccountDeletion := func(r *http.Request) bool { return r.Method == http.MethodDelete && r.URL.Path == "/v1/account" }
	registered := userregistry.Middleware(users, isAccountDeletion, limitBody(mux))
	gated := jwtauth.Middleware(v, isPublic, observability.RecordUser(registered))
	return observability.Middleware(routeOf(mux), writeInternalError, gated)
}

// routeOf returns the pattern of the contract a request matches ("GET /v1/products/barcode/{code}").
func routeOf(mux *http.ServeMux) func(*http.Request) string {
	return func(r *http.Request) string {
		if _, pattern := mux.Handler(r); pattern != "" {
			return pattern
		}
		return unmatchedRoute
	}
}

// limitBody caps the body of POST /v1/sync/push at 1 MB and of the auth routes at 16 KB. A body over the cap
// fails the generated decoder like malformed JSON, so it answers 400 VALIDATION_ERROR without being read to
// the end.
func limitBody(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case r.Method == http.MethodPost && r.URL.Path == "/v1/sync/push":
			r.Body = http.MaxBytesReader(w, r.Body, limits.SyncPushBodyMaxBytes)
		case strings.HasPrefix(r.URL.Path, "/v1/auth/"):
			r.Body = http.MaxBytesReader(w, r.Body, limits.AuthBodyMaxBytes)
		}
		next.ServeHTTP(w, r)
	})
}

// badRequest answers 400 VALIDATION_ERROR. It never echoes the input or the decoder error.
func badRequest(w http.ResponseWriter, r *http.Request, _ error) {
	writeError(w, r, http.StatusBadRequest, openapi.Error{Code: openapi.ErrorCodeVALIDATIONERROR, Message: "Request body is not valid."})
}

// internalError answers 500 INTERNAL_ERROR with a fixed message and logs the cause.
func internalError(w http.ResponseWriter, r *http.Request, err error) {
	slog.ErrorContext(r.Context(), "request failed", "error", err)
	writeInternalError(w, r)
}

// writeInternalError answers 500 INTERNAL_ERROR with a fixed message.
func writeInternalError(w http.ResponseWriter, r *http.Request) {
	writeError(w, r, http.StatusInternalServerError, openapi.Error{Code: openapi.ErrorCodeINTERNALERROR, Message: "Unexpected error."})
}

func writeError(w http.ResponseWriter, r *http.Request, status int, body openapi.Error) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(body); err != nil {
		slog.WarnContext(r.Context(), "write error body failed", "error", err)
	}
}
