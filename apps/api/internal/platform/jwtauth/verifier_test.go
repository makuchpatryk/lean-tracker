package jwtauth_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"

	"example.com/lean-tracker/apps/api/internal/platform/jwtauth"
	"example.com/lean-tracker/apps/api/internal/platform/jwtauth/jwttest"
)

const userID = "0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11"

// claims returns valid access-token claims; mutate returns them changed for one rejection case.
func claims(mutate func(jwt.MapClaims)) jwt.MapClaims {
	c := jwt.MapClaims{
		"sub": userID,
		"aud": "authenticated",
		"exp": time.Now().Add(time.Hour).Unix(),
	}
	if mutate != nil {
		mutate(c)
	}
	return c
}

func newVerifier(t *testing.T, jwksURL string) *jwtauth.Verifier {
	t.Helper()
	return newVerifierWith(t, jwtauth.Settings{JWKSURL: jwksURL, Audience: "authenticated"})
}

func newVerifierWith(t *testing.T, settings jwtauth.Settings) *jwtauth.Verifier {
	t.Helper()
	ctx, cancel := context.WithCancel(context.Background())
	t.Cleanup(cancel)
	v, err := jwtauth.NewVerifier(ctx, settings)
	if err != nil {
		t.Fatalf("NewVerifier() error = %v", err)
	}
	return v
}

func TestVerifyAcceptsValidTokenAndReturnsSub(t *testing.T) { // PRD §14, NFR-004
	jwksURL, sign := jwttest.NewIssuer(t)

	got, err := newVerifier(t, jwksURL).Verify(sign(claims(nil)))

	if err != nil || got.UserID != userID {
		t.Fatalf("Verify() = %q, %v; want %q, nil", got.UserID, err, userID)
	}
}

func TestVerifyReadsTheSignInTime(t *testing.T) { // SEC3: account deletion needs a recent sign-in
	const (
		authTime = int64(1_766_000_000)
		older    = int64(1_765_000_000)
		newer    = int64(1_765_500_000)
	)
	jwksURL, sign := jwttest.NewIssuer(t)
	v := newVerifier(t, jwksURL)
	amr := func(stamps ...int64) []map[string]any {
		methods := make([]map[string]any, 0, len(stamps))
		for _, s := range stamps {
			methods = append(methods, map[string]any{"method": "password", "timestamp": s})
		}
		return methods
	}
	tests := []struct {
		name   string
		mutate func(jwt.MapClaims)
		want   time.Time
	}{
		{"auth_time", func(c jwt.MapClaims) { c["auth_time"] = authTime }, time.Unix(authTime, 0)},
		{"auth_time wins over amr", func(c jwt.MapClaims) { c["auth_time"] = authTime; c["amr"] = amr(newer) }, time.Unix(authTime, 0)},
		{"amr alone", func(c jwt.MapClaims) { c["amr"] = amr(older) }, time.Unix(older, 0)},
		{"newest of several amr entries", func(c jwt.MapClaims) { c["amr"] = amr(older, newer, older) }, time.Unix(newer, 0)},
		{"neither", nil, time.Time{}},
		{"amr as plain method names", func(c jwt.MapClaims) { c["amr"] = []string{"pwd", "otp"} }, time.Time{}},
		{"auth_time that is not a number", func(c jwt.MapClaims) { c["auth_time"] = "yesterday" }, time.Time{}},
		{"auth_time zero falls back to amr", func(c jwt.MapClaims) { c["auth_time"] = 0; c["amr"] = amr(older) }, time.Unix(older, 0)},
		{"amr entry without a timestamp", func(c jwt.MapClaims) { c["amr"] = []map[string]any{{"method": "password"}} }, time.Time{}},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := v.Verify(sign(claims(tt.mutate)))

			if err != nil || got.UserID != userID {
				t.Fatalf("Verify() = %+v, %v; want the token accepted whatever its sign-in claims look like", got, err)
			}
			if !got.AuthTime.Equal(tt.want) {
				t.Fatalf("AuthTime = %v, want %v", got.AuthTime, tt.want)
			}
		})
	}
}

func TestVerifyRejectsInvalidTokens(t *testing.T) { // NFR-004
	jwksURL, sign := jwttest.NewIssuer(t)
	_, otherIssuerSign := jwttest.NewIssuer(t) // same kid, different key

	unsigned := func() string {
		tok := jwt.NewWithClaims(jwt.SigningMethodNone, claims(nil))
		tok.Header["kid"] = jwttest.KeyID
		s, err := tok.SignedString(jwt.UnsafeAllowNoneSignatureType)
		if err != nil {
			t.Fatal(err)
		}
		return s
	}()
	hs256 := func() string {
		tok := jwt.NewWithClaims(jwt.SigningMethodHS256, claims(nil))
		tok.Header["kid"] = jwttest.KeyID
		s, err := tok.SignedString([]byte("shared-secret-shared-secret-1234"))
		if err != nil {
			t.Fatal(err)
		}
		return s
	}()

	tests := []struct {
		name  string
		token string
	}{
		{"expired", sign(claims(func(c jwt.MapClaims) { c["exp"] = time.Now().Add(-time.Minute).Unix() }))},
		{"missing exp", sign(claims(func(c jwt.MapClaims) { delete(c, "exp") }))},
		{"wrong audience", sign(claims(func(c jwt.MapClaims) { c["aud"] = "anon" }))},
		{"missing audience", sign(claims(func(c jwt.MapClaims) { delete(c, "aud") }))},
		{"signed by another key", otherIssuerSign(claims(nil))},
		{"alg none", unsigned},
		{"alg HS256", hs256},
		{"missing sub", sign(claims(func(c jwt.MapClaims) { delete(c, "sub") }))},
		{"sub is not a UUID", sign(claims(func(c jwt.MapClaims) { c["sub"] = "user-1" }))},
		{"malformed string", "not-a-jwt"},
		{"empty string", ""},
	}
	v := newVerifier(t, jwksURL)
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := v.Verify(tt.token)

			if !errors.Is(err, jwtauth.ErrInvalidToken) || got != (jwtauth.Claims{}) {
				t.Fatalf("Verify() = %+v, %v; want no claims and ErrInvalidToken", got, err)
			}
		})
	}
}

func TestNewVerifierStartsWithUnreachableJWKS(t *testing.T) { // local runs have no Auth server
	_, sign := jwttest.NewIssuer(t)

	v := newVerifier(t, "http://127.0.0.1:9/auth/v1/.well-known/jwks.json")

	if _, err := v.Verify(sign(claims(nil))); !errors.Is(err, jwtauth.ErrInvalidToken) {
		t.Fatalf("Verify() error = %v; want ErrInvalidToken when no key can be fetched", err)
	}
}

func TestVerifyChecksTheConfiguredAudience(t *testing.T) {
	jwksURL, sign := jwttest.NewIssuer(t)
	v := newVerifierWith(t, jwtauth.Settings{JWKSURL: jwksURL, Audience: "lean-tracker"})

	if _, err := v.Verify(sign(claims(func(c jwt.MapClaims) { c["aud"] = "lean-tracker" }))); err != nil {
		t.Errorf("token for the configured audience: %v, want accepted", err)
	}
	if _, err := v.Verify(sign(claims(nil))); !errors.Is(err, jwtauth.ErrInvalidToken) {
		t.Errorf("token for another audience: %v, want ErrInvalidToken", err)
	}
}

func TestVerifyChecksTheIssuerOnlyWhenSet(t *testing.T) {
	const issuer = "https://example.supabase.co/auth/v1"
	jwksURL, sign := jwttest.NewIssuer(t)
	withIssuer := func(iss string) func(jwt.MapClaims) { return func(c jwt.MapClaims) { c["iss"] = iss } }
	checked := newVerifierWith(t, jwtauth.Settings{JWKSURL: jwksURL, Audience: "authenticated", Issuer: issuer})
	unchecked := newVerifier(t, jwksURL)

	tests := []struct {
		name    string
		v       *jwtauth.Verifier
		token   string
		wantErr bool
	}{
		{"set, matching iss", checked, sign(claims(withIssuer(issuer))), false},
		{"set, other iss", checked, sign(claims(withIssuer("https://evil.example.com"))), true},
		{"set, missing iss", checked, sign(claims(nil)), true},
		{"unset, any iss", unchecked, sign(claims(withIssuer("https://anything.example.com"))), false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			_, err := tt.v.Verify(tt.token)

			if tt.wantErr && !errors.Is(err, jwtauth.ErrInvalidToken) {
				t.Fatalf("Verify() error = %v, want ErrInvalidToken", err)
			}
			if !tt.wantErr && err != nil {
				t.Fatalf("Verify() error = %v, want nil", err)
			}
		})
	}
}
