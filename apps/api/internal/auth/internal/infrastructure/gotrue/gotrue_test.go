package gotrue_test

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
	"example.com/lean-tracker/apps/api/internal/auth/internal/infrastructure/gotrue"
)

const (
	secretKey = "secret-key-value"
	clientIP  = "203.0.113.7"
	userID    = "0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11"
	callback  = "io.github.makuchpatryk.leantracker://auth-callback"
	tokenBody = `{"access_token":"access","refresh_token":"refresh","expires_at":1798550000,
	  "user":{"id":"` + userID + `","email":"user@example.com","identities":[{"provider":"google"}]}}`
)

var (
	credentials = application.Credentials{Email: "user@example.com", Password: "secret-password"}
	link        = application.Link{State: "the-state", Challenge: "the-challenge"}
)

// seen is one request the fake GoTrue got.
type seen struct {
	method, path string
	query        url.Values
	header       http.Header
	body         map[string]string
}

// fakeGoTrue answers every request with status and body and records the last one.
func fakeGoTrue(t *testing.T, status int, body string) (*gotrue.Client, *seen) {
	t.Helper()
	last := &seen{}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		*last = seen{method: r.Method, path: r.URL.Path, query: r.URL.Query(), header: r.Header}
		raw, _ := io.ReadAll(r.Body)
		_ = json.Unmarshal(raw, &last.body)
		w.WriteHeader(status)
		_, _ = io.WriteString(w, body)
	}))
	t.Cleanup(server.Close)
	return gotrue.New(server.URL+"/", secretKey), last
}

func TestSignInSendsTheSecretKeyAndTheAddressOfTheUser(t *testing.T) {
	client, got := fakeGoTrue(t, http.StatusOK, tokenBody)

	session, err := client.SignIn(context.Background(), clientIP, credentials)

	if err != nil {
		t.Fatalf("SignIn() = %v", err)
	}
	want := domain.Session{
		AccessToken: "access", RefreshToken: "refresh", ExpiresAt: time.Unix(1798550000, 0).UTC(),
		UserID: userID, Email: "user@example.com", ReauthMethod: domain.ReauthGoogle,
	}
	if session != want {
		t.Errorf("session = %+v, want %+v", session, want)
	}
	if got.method != http.MethodPost || got.path != "/auth/v1/token" || got.query.Get("grant_type") != "password" {
		t.Errorf("called %s %s %v", got.method, got.path, got.query)
	}
	if got.header.Get("apikey") != secretKey || got.header.Get("Sb-Forwarded-For") != clientIP {
		t.Errorf("apikey = %q, Sb-Forwarded-For = %q", got.header.Get("apikey"), got.header.Get("Sb-Forwarded-For"))
	}
	if got.header.Get("Authorization") != "" {
		t.Error("the secret key must not go into Authorization")
	}
	if got.body["email"] != credentials.Email || got.body["password"] != credentials.Password {
		t.Errorf("body = %v", got.body)
	}
}

func TestAnUnknownAddressSendsNoHeader(t *testing.T) {
	client, got := fakeGoTrue(t, http.StatusOK, tokenBody)

	_, _ = client.Refresh(context.Background(), "", "refresh")

	if _, sent := got.header["Sb-Forwarded-For"]; sent {
		t.Error("Sb-Forwarded-For sent without an address")
	}
}

func TestTokenGrants(t *testing.T) {
	client, got := fakeGoTrue(t, http.StatusOK, tokenBody)

	if _, err := client.Exchange(context.Background(), clientIP, "code", "verifier"); err != nil {
		t.Fatal(err)
	}
	if got.query.Get("grant_type") != "pkce" || got.body["auth_code"] != "code" || got.body["code_verifier"] != "verifier" {
		t.Errorf("exchange sent %v %v", got.query, got.body)
	}
	if _, err := client.Refresh(context.Background(), clientIP, "old"); err != nil {
		t.Fatal(err)
	}
	if got.query.Get("grant_type") != "refresh_token" || got.body["refresh_token"] != "old" {
		t.Errorf("refresh sent %v %v", got.query, got.body)
	}
}

func TestSignUp(t *testing.T) {
	for _, tc := range []struct {
		name, body  string
		wantSession bool
		wantErr     error
	}{
		{"waits for the confirmation", `{"id":"` + userID + `","identities":[{"provider":"email"}]}`, false, nil},
		{"existing email has no identities", `{"id":"` + userID + `","identities":[]}`, false, domain.ErrEmailTaken},
		{"no confirmation needed", tokenBody, true, nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			client, got := fakeGoTrue(t, http.StatusOK, tc.body)

			session, err := client.SignUp(context.Background(), clientIP, credentials, link)

			if !errors.Is(err, tc.wantErr) || (session != nil) != tc.wantSession {
				t.Fatalf("SignUp() = %v, %v, want session %v, error %v", session, err, tc.wantSession, tc.wantErr)
			}
			if got.path != "/auth/v1/signup" || got.query.Get("redirect_to") != callback+"?state=the-state" {
				t.Errorf("called %s %v", got.path, got.query)
			}
			if got.body["code_challenge"] != "the-challenge" || got.body["code_challenge_method"] != "s256" {
				t.Errorf("body = %v", got.body)
			}
		})
	}
}

func TestSendResetCarriesTheLink(t *testing.T) {
	client, got := fakeGoTrue(t, http.StatusOK, `{}`)

	err := client.SendReset(context.Background(), clientIP, credentials.Email, link)

	if err != nil || got.path != "/auth/v1/recover" || got.query.Get("redirect_to") != callback+"?state=the-state" {
		t.Fatalf("err = %v, called %s %v", err, got.path, got.query)
	}
	if _, sent := got.body["password"]; sent || got.body["code_challenge"] != "the-challenge" {
		t.Errorf("body = %v", got.body)
	}
}

func TestAuthorizeURLHoldsNoKey(t *testing.T) {
	address := gotrue.New("https://ref.supabase.co", secretKey).AuthorizeURL(domain.Apple, link)

	u, err := url.Parse(address)
	if err != nil || u.Host != "ref.supabase.co" || u.Path != "/auth/v1/authorize" {
		t.Fatalf("address = %q (%v)", address, err)
	}
	q := u.Query()
	if q.Get("provider") != "apple" || q.Get("redirect_to") != callback+"?state=the-state" || q.Get("code_challenge") != "the-challenge" || q.Get("code_challenge_method") != "s256" {
		t.Errorf("query = %v", q)
	}
	if strings.Contains(address, secretKey) {
		t.Error("the address holds the secret key")
	}
}

func TestCallsOfASignedInUserCarryTheirToken(t *testing.T) {
	client, got := fakeGoTrue(t, http.StatusNoContent, "")

	if err := client.SignOut(context.Background(), clientIP, "access"); err != nil {
		t.Fatal(err)
	}
	if got.path != "/auth/v1/logout" || got.query.Get("scope") != "local" || got.header.Get("Authorization") != "Bearer access" {
		t.Errorf("sign-out called %s %v with %q", got.path, got.query, got.header.Get("Authorization"))
	}
	if err := client.SetPassword(context.Background(), clientIP, "access", "new-password"); err != nil {
		t.Fatal(err)
	}
	if got.method != http.MethodPut || got.path != "/auth/v1/user" || got.header.Get("Authorization") != "Bearer access" || got.body["password"] != "new-password" {
		t.Errorf("set password called %s %s %v", got.method, got.path, got.body)
	}
}

func TestErrorsAreMappedByCodeNotByText(t *testing.T) { // AD5
	for _, tc := range []struct {
		name   string
		status int
		body   string
		want   error
	}{
		{"wrong password", 400, `{"error_code":"invalid_credentials","msg":"x"}`, domain.ErrWrongCredentials},
		{"not confirmed", 400, `{"error_code":"email_not_confirmed","msg":"x"}`, domain.ErrEmailNotConfirmed},
		{"email taken", 422, `{"error_code":"user_already_exists","msg":"x"}`, domain.ErrEmailTaken},
		{"link expired", 422, `{"error_code":"flow_state_expired","msg":"x"}`, domain.ErrCodeInvalid},
		{"refresh token spent", 400, `{"error_code":"refresh_token_already_used","msg":"x"}`, domain.ErrSessionEnded},
		{"user deleted", 404, `{"error_code":"user_not_found","msg":"x"}`, domain.ErrAccountGone},
		{"weak password", 422, `{"error_code":"weak_password","msg":"x"}`, domain.ErrRejected},
		{"too many requests", 429, `{"error_code":"over_request_rate_limit","msg":"x"}`, domain.ErrRateLimited},
		{"provider error", 500, `{"error_code":"unexpected_failure","msg":"x"}`, domain.ErrUnavailable},
		{"wrong secret key at the gateway", 401, `{"message":"Invalid API key"}`, domain.ErrUnavailable},
		{"known text without a code", 400, `{"msg":"Invalid login credentials"}`, domain.ErrUnavailable},
		{"not JSON", 502, `<html>`, domain.ErrUnavailable},
	} {
		t.Run(tc.name, func(t *testing.T) {
			client, _ := fakeGoTrue(t, tc.status, tc.body)

			_, err := client.SignIn(context.Background(), clientIP, credentials)

			if !errors.Is(err, tc.want) {
				t.Fatalf("err = %v, want %v", err, tc.want)
			}
		})
	}
}

func TestAnIncompleteSessionIsNotASession(t *testing.T) {
	for _, body := range []string{`{}`, `not json`, `{"access_token":"access","refresh_token":"refresh","expires_at":1,"user":{"id":"not-a-uuid"}}`} {
		client, _ := fakeGoTrue(t, http.StatusOK, body)
		if _, err := client.SignIn(context.Background(), clientIP, credentials); !errors.Is(err, domain.ErrUnavailable) {
			t.Errorf("answer %q: err = %v, want ErrUnavailable", body, err)
		}
	}
}

func TestErrorsHoldNoSecret(t *testing.T) {
	refused, _ := fakeGoTrue(t, http.StatusBadRequest, `{"error_code":"invalid_credentials","msg":"user@example.com secret-password"}`)
	down := gotrue.New("http://127.0.0.1:1", secretKey) // nothing listens on port 1
	for name, client := range map[string]*gotrue.Client{"refused": refused, "down": down} {
		_, err := client.SignUp(context.Background(), clientIP, credentials, link)
		if err == nil {
			t.Fatalf("%s: err = nil, want an error", name)
		}
		for _, secret := range []string{secretKey, credentials.Email, credentials.Password, link.State} {
			if strings.Contains(err.Error(), secret) {
				t.Errorf("%s: error %q holds %q", name, err, secret)
			}
		}
	}
}
