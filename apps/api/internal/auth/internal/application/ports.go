// Package application holds the use cases of the auth module: every sign-in, session and password call of the
// phone goes through them to the auth provider (AD22).
package application

import (
	"context"
	"time"

	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
)

// Credentials are an email and a password on their way to the provider. They are never stored or logged.
type Credentials struct {
	Email    string
	Password string
}

// Link ties a flow at the provider to its PendingSignIn: State comes back with the link, Challenge is the
// PKCE challenge of the verifier the API keeps.
type Link struct {
	State     string
	Challenge string
}

// Provider is the auth provider. clientIP is the address of the phone, passed on so that the provider's own
// limits count each user and not the API; empty means unknown. Every error is one of the domain errors.
type Provider interface {
	// SignUp creates an account. The session is nil when the email must be confirmed first.
	SignUp(ctx context.Context, clientIP string, credentials Credentials, link Link) (*domain.Session, error)
	SignIn(ctx context.Context, clientIP string, credentials Credentials) (domain.Session, error)
	// AuthorizeURL is the address the phone opens in the browser to sign in with a social provider.
	AuthorizeURL(provider domain.SocialProvider, link Link) string
	Exchange(ctx context.Context, clientIP, code, verifier string) (domain.Session, error)
	Refresh(ctx context.Context, clientIP, refreshToken string) (domain.Session, error)
	SendReset(ctx context.Context, clientIP, email string, link Link) error
	SetPassword(ctx context.Context, clientIP, accessToken, password string) error
	SignOut(ctx context.Context, clientIP, accessToken string) error
}

// PKCEStore keeps the started flows, shared by all instances of the API.
type PKCEStore interface {
	Save(ctx context.Context, state string, pending domain.PendingSignIn, ttl time.Duration) error
	// Take returns the flow and removes it in one step; false when there is none.
	Take(ctx context.Context, state string) (domain.PendingSignIn, bool, error)
}

// LoginLimiter counts calls per key and says whether a call is within limit calls per window. It is shared by
// all instances. An error means it could not count.
type LoginLimiter interface {
	Allow(ctx context.Context, key string, limit int, window time.Duration) (bool, error)
}
