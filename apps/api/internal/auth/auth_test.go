package auth_test

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/auth"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
)

const (
	deviceKey = "device-key-of-the-phone-that-started-it"
	session   = `{"access_token":"access-token-value","refresh_token":"refresh-token-value","expires_at":1798550000,
	  "user":{"id":"0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11","email":"user@example.com","identities":[{"provider":"email"}]}}`
)

// memoryStore stands in for the shared Redis: no limit is ever reached and nothing expires.
type memoryStore map[string]string

func (memoryStore) Allow(context.Context, string, int, time.Duration) (bool, error) {
	return true, nil
}

func (m memoryStore) Put(_ context.Context, key, value string, _ time.Duration) (bool, error) {
	m[key] = value
	return true, nil
}

func (m memoryStore) Take(_ context.Context, key string) (string, bool, error) {
	value, found := m[key]
	delete(m, key)
	return value, found, nil
}

// otherRoutes panics when called; one level deeper than AuthHandler, so its auth routes do not collide.
type otherRoutes struct{ openapi.StrictServerInterface }

// api is the whole generated server with only the auth routes implemented.
type api struct {
	otherRoutes
	*auth.AuthHandler
}

// newAPI serves the auth routes in front of a provider that answers every call with status and body.
func newAPI(t *testing.T, status int, body string) (http.Handler, *http.Header) {
	t.Helper()
	sent := &http.Header{}
	provider := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		*sent = r.Header
		w.WriteHeader(status)
		_, _ = io.WriteString(w, body)
	}))
	t.Cleanup(provider.Close)
	handler, err := auth.New("supabase", provider.URL, "secret-key-value", memoryStore{})
	if err != nil {
		t.Fatal(err)
	}
	mux := http.NewServeMux()
	openapi.HandlerWithOptions(openapi.NewStrictHandler(api{AuthHandler: handler}, nil), openapi.StdHTTPServerOptions{BaseRouter: mux})
	return auth.WithCaller(mux), sent
}

func send(t *testing.T, handler http.Handler, method, path, body, token string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequestWithContext(t.Context(), method, path, strings.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("X-Forwarded-For", "1.1.1.1, 203.0.113.7")
	req.Header.Set("Sb-Forwarded-For", "9.9.9.9") // a client must not choose its address
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	return rec
}

func TestSignInReturnsTheSessionAndPassesTheSeenAddressOn(t *testing.T) {
	handler, sent := newAPI(t, http.StatusOK, session)

	rec := send(t, handler, http.MethodPost, "/v1/auth/sign-in", `{"email":"user@example.com","password":"password"}`, "")

	var got openapi.Session
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil || rec.Code != http.StatusOK {
		t.Fatalf("status = %d, body %q (%v)", rec.Code, rec.Body.String(), err)
	}
	if got.AccessToken != "access-token-value" || got.ReauthMethod != openapi.ReauthMethodPassword || got.Email == nil || *got.Email != "user@example.com" {
		t.Errorf("session = %+v", got)
	}
	if values := sent.Values("Sb-Forwarded-For"); len(values) != 1 || values[0] != "203.0.113.7" {
		t.Errorf("Sb-Forwarded-For = %v, want only 203.0.113.7", values)
	}
	if rec.Header().Get("Cache-Control") != "no-store" {
		t.Error("an answer with tokens can be cached")
	}
}

func TestProviderErrorsBecomeContractCodes(t *testing.T) {
	const (
		credentials = `{"email":"user@example.com","password":"password"}` //nolint:gosec // G101: a made-up password of a test request
		signUp      = `{"email":"user@example.com","password":"password","device_key":"` + deviceKey + `"}`
		refresh     = `{"refresh_token":"refresh"}`
		newPassword = `{"password":"password"}`
	)
	for _, tc := range []struct {
		name, method, path, body string
		status                   int
		errorCode                string
		wantStatus               int
		want                     openapi.ErrorCode
	}{
		{"wrong password", http.MethodPost, "/v1/auth/sign-in", credentials, 400, "invalid_credentials", 401, openapi.ErrorCodeWRONGCREDENTIALS},
		{"not confirmed", http.MethodPost, "/v1/auth/sign-in", credentials, 400, "email_not_confirmed", 403, openapi.ErrorCodeEMAILNOTCONFIRMED},
		{"provider limit", http.MethodPost, "/v1/auth/sign-in", credentials, 429, "over_request_rate_limit", 429, openapi.ErrorCodeRATELIMITED},
		{"provider down", http.MethodPost, "/v1/auth/sign-in", credentials, 500, "unexpected_failure", 503, openapi.ErrorCodeAUTHUNAVAILABLE},
		{"email taken", http.MethodPost, "/v1/auth/sign-up", signUp, 422, "user_already_exists", 409, openapi.ErrorCodeEMAILALREADYREGISTERED},
		{"weak password", http.MethodPost, "/v1/auth/sign-up", signUp, 422, "weak_password", 400, openapi.ErrorCodeVALIDATIONERROR},
		{"refresh refused", http.MethodPost, "/v1/auth/refresh", refresh, 400, "refresh_token_not_found", 401, openapi.ErrorCodeUNAUTHORIZED},
		{"refresh of a deleted user", http.MethodPost, "/v1/auth/refresh", refresh, 404, "user_not_found", 401, openapi.ErrorCodeACCOUNTDELETED},
		{"refresh while the provider is down", http.MethodPost, "/v1/auth/refresh", refresh, 502, "", 503, openapi.ErrorCodeAUTHUNAVAILABLE},
		{"new password of an ended session", http.MethodPut, "/v1/auth/password", newPassword, 403, "session_not_found", 401, openapi.ErrorCodeUNAUTHORIZED},
	} {
		t.Run(tc.name, func(t *testing.T) {
			handler, _ := newAPI(t, tc.status, `{"error_code":"`+tc.errorCode+`"}`)

			rec := send(t, handler, tc.method, tc.path, tc.body, "access")

			var got openapi.Error
			if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil || rec.Code != tc.wantStatus || got.Code != tc.want {
				t.Fatalf("got %d %q (%v), want %d %s", rec.Code, rec.Body.String(), err, tc.wantStatus, tc.want)
			}
		})
	}
}

func TestOauthLinkIsExchangedOnce(t *testing.T) {
	handler, _ := newAPI(t, http.StatusOK, session)
	rec := send(t, handler, http.MethodPost, "/v1/auth/oauth/start", `{"provider":"google","purpose":"reauth","device_key":"`+deviceKey+`"}`, "")
	var started openapi.AuthStarted
	if err := json.Unmarshal(rec.Body.Bytes(), &started); err != nil || rec.Code != http.StatusOK {
		t.Fatalf("start: %d %q (%v)", rec.Code, rec.Body.String(), err)
	}
	address, err := url.Parse(started.Url)
	if err != nil {
		t.Fatal(err)
	}
	callback, err := url.Parse(address.Query().Get("redirect_to"))
	if err != nil {
		t.Fatal(err)
	}
	exchange := `{"code":"code","state":"` + callback.Query().Get("state") + `","device_key":"` + deviceKey + `"}`

	first := send(t, handler, http.MethodPost, "/v1/auth/exchange", exchange, "")
	second := send(t, handler, http.MethodPost, "/v1/auth/exchange", exchange, "")

	var got openapi.ExchangeResult
	if err := json.Unmarshal(first.Body.Bytes(), &got); err != nil || first.Code != http.StatusOK || got.Flow != openapi.AuthFlowReauth {
		t.Fatalf("first exchange: %d %q (%v)", first.Code, first.Body.String(), err)
	}
	var refused openapi.Error
	if err := json.Unmarshal(second.Body.Bytes(), &refused); err != nil || second.Code != http.StatusBadRequest || refused.Code != openapi.ErrorCodeAUTHCODEINVALID {
		t.Fatalf("second exchange: %d %q (%v), want 400 AUTH_CODE_INVALID", second.Code, second.Body.String(), err)
	}
}

func TestInvalidBodiesDoNotReachTheProvider(t *testing.T) {
	handler, sent := newAPI(t, http.StatusOK, session)
	for path, body := range map[string]string{
		"/v1/auth/sign-in":     `{"email":"no-at-sign","password":"password"}`,
		"/v1/auth/sign-up":     `{"email":"user@example.com","password":"password","device_key":"short"}`,
		"/v1/auth/oauth/start": `{"provider":"github","purpose":"signin","device_key":"` + deviceKey + `"}`,
		"/v1/auth/exchange":    `{"code":"","state":"state","device_key":"` + deviceKey + `"}`,
		"/v1/auth/refresh":     `{"refresh_token":""}`,
		"/v1/auth/reset":       `{"email":"` + strings.Repeat("x", 300) + `@example.com","device_key":"` + deviceKey + `"}`,
	} {
		rec := send(t, handler, http.MethodPost, path, body, "")
		var got openapi.Error
		if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil || rec.Code != http.StatusBadRequest || got.Code != openapi.ErrorCodeVALIDATIONERROR {
			t.Errorf("%s: %d %q, want 400 VALIDATION_ERROR", path, rec.Code, rec.Body.String())
		}
	}
	if len(*sent) != 0 {
		t.Error("an invalid body reached the provider")
	}
}

// Not parallel: it replaces the default logger.
func TestNothingSecretIsLogged(t *testing.T) { // code-quality: security and privacy
	var logs bytes.Buffer
	previous := slog.Default()
	slog.SetDefault(slog.New(slog.NewJSONHandler(&logs, &slog.HandlerOptions{Level: slog.LevelDebug})))
	t.Cleanup(func() { slog.SetDefault(previous) })
	const body = `{"email":"user@example.com","password":"secret-password","device_key":"` + deviceKey + `","refresh_token":"secret-refresh"}`
	for _, status := range []int{http.StatusUnprocessableEntity, http.StatusInternalServerError} {
		handler, _ := newAPI(t, status, `{"error_code":"weak_password","msg":"user@example.com secret-password"}`)
		for _, path := range []string{"/v1/auth/sign-up", "/v1/auth/sign-in", "/v1/auth/reset", "/v1/auth/refresh"} {
			send(t, handler, http.MethodPost, path, body, "")
		}
		send(t, handler, http.MethodPut, "/v1/auth/password", body, "secret-access")
	}

	if logs.Len() == 0 {
		t.Fatal("nothing was logged, the test proves nothing")
	}
	for _, secret := range []string{"user@example.com", "secret-password", "secret-refresh", "secret-access", "secret-key-value", deviceKey} {
		if strings.Contains(logs.String(), secret) {
			t.Errorf("the log holds %q", secret)
		}
	}
}

func TestNewRefusesAnUnknownProvider(t *testing.T) {
	if _, err := auth.New("other", "https://auth.example.com", "key", memoryStore{}); err == nil {
		t.Fatal("err = nil, want an error")
	}
}
