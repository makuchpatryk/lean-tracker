// Package jwtauth verifies access tokens of the auth provider (JWT signed with a key from its JWKS) and
// guards HTTP routes with them (PRD §14, NFR-004).
package jwtauth

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"regexp"
	"time"

	"github.com/MicahParks/keyfunc/v3"
	"github.com/golang-jwt/jwt/v5"
)

// jwksTimeout bounds the one fetch NewVerifier makes, so a hanging Auth host cannot stall startup.
const jwksTimeout = 5 * time.Second

// ErrInvalidToken is returned for every token that must be rejected.
var ErrInvalidToken = errors.New("jwtauth: invalid token")

var uuidPattern = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$`)

// Verifier checks access tokens against the project's JWKS.
type Verifier struct {
	keys   keyfunc.Keyfunc
	parser *jwt.Parser
}

// Settings describe the tokens of the auth provider.
type Settings struct {
	JWKSURL  string // where the signing keys are published
	Audience string // the required `aud` (PRD §14)
	Issuer   string // the required `iss`; empty means not checked
}

// NewVerifier never fails because the JWKS is unreachable: a failed first fetch is logged, the key set is
// retried when a token with an unknown `kid` arrives and refreshed in the background. Local runs have no
// Auth server; every token is then rejected and /v1/health still works.
func NewVerifier(ctx context.Context, settings Settings) (*Verifier, error) {
	keys, err := keyfunc.NewDefaultOverrideCtx(ctx, []string{settings.JWKSURL}, keyfunc.Override{
		HTTPTimeout: jwksTimeout,
		RefreshErrorHandlerFunc: func(string) func(context.Context, error) {
			return func(ctx context.Context, err error) {
				slog.WarnContext(ctx, "jwks refresh failed", "error", err)
			}
		},
	})
	if err != nil {
		return nil, fmt.Errorf("jwtauth: create key set: %w", err)
	}
	options := []jwt.ParserOption{
		jwt.WithValidMethods([]string{"ES256", "RS256"}),
		jwt.WithAudience(settings.Audience),
		jwt.WithExpirationRequired(),
	}
	if settings.Issuer != "" {
		options = append(options, jwt.WithIssuer(settings.Issuer))
	}
	return &Verifier{keys: keys, parser: jwt.NewParser(options...)}, nil
}

// Claims is what the API takes from a verified access token.
type Claims struct {
	UserID string // the `sub`, a UUID
	// AuthTime is when the user last signed in: the `auth_time` claim, or when it is missing the newest
	// `timestamp` of the `amr` entries (Supabase puts its sign-in time there). Zero when the token has neither.
	AuthTime time.Time
}

// tokenClaims are the claims read from the token; the sign-in time claims stay raw because their shape differs
// between providers and a shape we do not understand must not reject an otherwise valid token.
type tokenClaims struct {
	jwt.RegisteredClaims
	AuthTime json.RawMessage `json:"auth_time"`
	AMR      json.RawMessage `json:"amr"`
}

// Verify checks signature (ES256 or RS256 only), exp (required), aud, iss (when set), and that sub is a
// UUID. It returns the user and the time of the last sign-in.
func (v *Verifier) Verify(token string) (Claims, error) {
	claims := &tokenClaims{}
	if _, err := v.parser.ParseWithClaims(token, claims, v.keys.Keyfunc); err != nil {
		return Claims{}, fmt.Errorf("%w: %w", ErrInvalidToken, err)
	}
	if !uuidPattern.MatchString(claims.Subject) {
		return Claims{}, fmt.Errorf("%w: sub is not a UUID", ErrInvalidToken)
	}
	return Claims{UserID: claims.Subject, AuthTime: signInTime(claims)}, nil
}

// signInTime reads `auth_time` (seconds since the epoch) and, without it, the newest `amr[].timestamp`. A value
// that is not a positive number is ignored, so a token without a usable sign-in time still verifies and only
// fails the checks that need one.
func signInTime(c *tokenClaims) time.Time {
	var authTime float64
	if json.Unmarshal(c.AuthTime, &authTime) == nil && authTime > 0 {
		return time.Unix(int64(authTime), 0).UTC()
	}
	var methods []struct {
		Timestamp float64 `json:"timestamp"`
	}
	if json.Unmarshal(c.AMR, &methods) != nil {
		return time.Time{}
	}
	var newest float64
	for _, m := range methods {
		newest = max(newest, m.Timestamp)
	}
	if newest <= 0 {
		return time.Time{}
	}
	return time.Unix(int64(newest), 0).UTC()
}
