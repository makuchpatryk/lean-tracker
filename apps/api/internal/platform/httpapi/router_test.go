package httpapi_test

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/getkin/kin-openapi/openapi3"
	"github.com/golang-jwt/jwt/v5"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/platform/httpapi"
	"example.com/lean-tracker/apps/api/internal/platform/jwtauth"
	"example.com/lean-tracker/apps/api/internal/platform/jwtauth/jwttest"
	"example.com/lean-tracker/apps/api/internal/platform/userregistry"
)

// testAPI is the whole generated server interface for router tests: real health, a stub sync push.
// The embedded interface is nil, so a route the tests do not stub panics instead of passing silently,
// and a new route in the contract does not break compilation.
type testAPI struct {
	openapi.StrictServerInterface
	health *httpapi.HealthServer
}

func newTestAPI(db httpapi.Pinger) testAPI { return testAPI{health: httpapi.NewHealthServer(db)} }

func (a testAPI) GetHealth(ctx context.Context, r openapi.GetHealthRequestObject) (openapi.GetHealthResponseObject, error) {
	return a.health.GetHealth(ctx, r)
}

func (testAPI) SyncPush(context.Context, openapi.SyncPushRequestObject) (openapi.SyncPushResponseObject, error) {
	return openapi.SyncPush200JSONResponse{}, nil
}

func (testAPI) SyncPull(context.Context, openapi.SyncPullRequestObject) (openapi.SyncPullResponseObject, error) {
	return openapi.SyncPull200JSONResponse{}, nil
}

func (testAPI) DeleteAccount(context.Context, openapi.DeleteAccountRequestObject) (openapi.DeleteAccountResponseObject, error) {
	return openapi.DeleteAccount204Response{}, nil
}

func (testAPI) AuthSignIn(context.Context, openapi.AuthSignInRequestObject) (openapi.AuthSignInResponseObject, error) {
	return openapi.AuthSignIn200JSONResponse{}, nil
}

// fakeUsers is the user registry with a fixed answer: every user is active, or every account deleted.
type fakeUsers struct{ active bool }

func (f fakeUsers) Ensure(context.Context, string) (bool, error) { return f.active, nil }

func newRouter(t *testing.T) (handler http.Handler, validToken string) {
	t.Helper()
	return newRouterFor(t, fakeUsers{active: true})
}

func newRouterFor(t *testing.T, users userregistry.Users) (handler http.Handler, validToken string) {
	t.Helper()
	jwksURL, sign := jwttest.NewIssuer(t)
	ctx, cancel := context.WithCancel(context.Background())
	t.Cleanup(cancel)
	verifier, err := jwtauth.NewVerifier(ctx, jwtauth.Settings{JWKSURL: jwksURL, Audience: "authenticated"})
	if err != nil {
		t.Fatalf("NewVerifier() error = %v", err)
	}
	valid := sign(jwt.MapClaims{
		"sub": "0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11",
		"aud": "authenticated",
		"exp": time.Now().Add(time.Hour).Unix(),
	})
	return httpapi.NewHandler(verifier, users, newTestAPI(fakePinger{})), valid
}

func TestRouterRequiresJWTOnPrivateAndUnknownPaths(t *testing.T) { // NFR-004, M1 definition of done
	jwksURL, sign := jwttest.NewIssuer(t)
	ctx, cancel := context.WithCancel(context.Background())
	t.Cleanup(cancel)
	verifier, err := jwtauth.NewVerifier(ctx, jwtauth.Settings{JWKSURL: jwksURL, Audience: "authenticated"})
	if err != nil {
		t.Fatalf("NewVerifier() error = %v", err)
	}
	handler := httpapi.NewHandler(verifier, fakeUsers{active: true}, newTestAPI(fakePinger{}))

	valid := sign(jwt.MapClaims{
		"sub": "0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11",
		"aud": "authenticated",
		"exp": time.Now().Add(time.Hour).Unix(),
	})
	expired := sign(jwt.MapClaims{
		"sub": "0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11",
		"aud": "authenticated",
		"exp": time.Now().Add(-time.Minute).Unix(),
	})

	tests := []struct {
		name   string
		method string
		path   string
		token  string
		want   int
	}{
		{"health without token", http.MethodGet, "/v1/health", "", http.StatusOK},
		{"other method on health without token", http.MethodPost, "/v1/health", "", http.StatusUnauthorized},
		{"unknown path without token", http.MethodGet, "/v1/unknown", "", http.StatusUnauthorized},
		{"root without token", http.MethodGet, "/", "", http.StatusUnauthorized},
		{"unknown path with valid token", http.MethodGet, "/v1/unknown", valid, http.StatusNotFound},
		{"unknown path with expired token", http.MethodGet, "/v1/unknown", expired, http.StatusUnauthorized},
		{"push without token", http.MethodPost, "/v1/sync/push", "", http.StatusUnauthorized},
		{"pull without token", http.MethodGet, "/v1/sync/pull?cursor=0", "", http.StatusUnauthorized},
		{"pull with expired token", http.MethodGet, "/v1/sync/pull?cursor=0", expired, http.StatusUnauthorized},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			req := httptest.NewRequestWithContext(t.Context(), tt.method, tt.path, nil)
			if tt.token != "" {
				req.Header.Set("Authorization", "Bearer "+tt.token)
			}
			rec := httptest.NewRecorder()

			handler.ServeHTTP(rec, req)

			if rec.Code != tt.want {
				t.Fatalf("%s %s = %d, want %d", tt.method, tt.path, rec.Code, tt.want)
			}
		})
	}
}

// noUsers fails the test when the user registry is asked.
type noUsers struct{ t *testing.T }

func (n noUsers) Ensure(context.Context, string) (bool, error) {
	n.t.Error("the user registry was asked on a public route")
	return true, nil
}

// TestRouterOpensExactlyThePublicRoutesOfTheContract calls every operation without a token: the ones with
// `security: []` pass the gate, the rest answer 401. An empty body stops an auth route at 400, before a handler.
func TestRouterOpensExactlyThePublicRoutesOfTheContract(t *testing.T) { // NFR-004, AD22
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	handler, _ := newRouterFor(t, noUsers{t})
	public := 0
	for path, item := range doc.Paths.Map() {
		for method, operation := range item.Operations() {
			isPublic := operation.Security != nil && len(*operation.Security) == 0
			if isPublic {
				public++
			}
			rec := httptest.NewRecorder()

			handler.ServeHTTP(rec, httptest.NewRequestWithContext(t.Context(), method, path, nil))

			if open := rec.Code != http.StatusUnauthorized; open != isPublic {
				t.Errorf("%s %s without a token = %d, public in the contract = %v", method, path, rec.Code, isPublic)
			}
		}
	}
	if public != 7 {
		t.Errorf("public operations = %d, want health and 6 auth routes", public)
	}
}

func TestRouterRefusesAnAuthBodyOverTheLimit(t *testing.T) {
	handler, _ := newRouter(t)
	for _, tc := range []struct {
		name string
		body string
		want int
	}{
		{"over the limit", `{"email":"` + strings.Repeat("x", limits.AuthBodyMaxBytes) + `","password":"p"}`, http.StatusBadRequest},
		{"small body", `{"email":"a@b.co","password":"password"}`, http.StatusOK},
	} {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, "/v1/auth/sign-in", strings.NewReader(tc.body))
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()

			handler.ServeHTTP(rec, req)

			if rec.Code != tc.want {
				t.Fatalf("status = %d, want %d", rec.Code, tc.want)
			}
		})
	}
}

func TestRouterAnswersMalformedJSONWithJSONValidationError(t *testing.T) {
	handler, token := newRouter(t)
	req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, "/v1/sync/push", strings.NewReader(`{"entries":`))
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()

	handler.ServeHTTP(rec, req)

	if rec.Code != http.StatusBadRequest {
		t.Fatalf("status = %d, want 400", rec.Code)
	}
	if ct := rec.Header().Get("Content-Type"); ct != "application/json" {
		t.Errorf("Content-Type = %q, want application/json", ct)
	}
	var body openapi.Error
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("body %q is not JSON: %v", rec.Body.String(), err)
	}
	if body.Code != openapi.ErrorCodeVALIDATIONERROR {
		t.Errorf("code = %s, want VALIDATION_ERROR", body.Code)
	}
	if strings.Contains(rec.Body.String(), "entries") {
		t.Errorf("body echoes the input: %s", rec.Body.String())
	}
}

func TestRouterRefusesAPushBodyOverOneMegabyte(t *testing.T) {
	handler, token := newRouter(t)
	padding := strings.Repeat("x", limits.SyncPushBodyMaxBytes)
	for _, tc := range []struct {
		name string
		body string
		want int
	}{
		{"over the limit", `{"entries":[],"padding":"` + padding + `"}`, http.StatusBadRequest},
		{"small body", `{"entries":[]}`, http.StatusOK},
	} {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequestWithContext(t.Context(), http.MethodPost, "/v1/sync/push", strings.NewReader(tc.body))
			req.Header.Set("Authorization", "Bearer "+token)
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()

			handler.ServeHTTP(rec, req)

			if rec.Code != tc.want {
				t.Fatalf("status = %d, want %d", rec.Code, tc.want)
			}
			if tc.want == http.StatusBadRequest {
				var body openapi.Error
				if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil || body.Code != openapi.ErrorCodeVALIDATIONERROR {
					t.Fatalf("body %q: %v", rec.Body.String(), err)
				}
			}
		})
	}
}

func TestRouterRefusesADeletedAccountEverywhereButItsDeletion(t *testing.T) { // FR-016
	handler, token := newRouterFor(t, fakeUsers{active: false})
	for _, tc := range []struct {
		method, path string
		want         int
	}{
		{http.MethodGet, "/v1/sync/pull?cursor=0", http.StatusUnauthorized},
		{http.MethodGet, "/v1/products/search?q=oats", http.StatusUnauthorized},
		{http.MethodDelete, "/v1/account", http.StatusNoContent},
		{http.MethodGet, "/v1/health", http.StatusOK},
	} {
		req := httptest.NewRequestWithContext(t.Context(), tc.method, tc.path, nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()

		handler.ServeHTTP(rec, req)

		if rec.Code != tc.want {
			t.Fatalf("%s %s = %d, want %d", tc.method, tc.path, rec.Code, tc.want)
		}
		if tc.want == http.StatusUnauthorized {
			var body openapi.Error
			if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil || body.Code != openapi.ErrorCodeACCOUNTDELETED {
				t.Errorf("%s %s body %q, want ACCOUNT_DELETED", tc.method, tc.path, rec.Body.String())
			}
		}
	}
}
