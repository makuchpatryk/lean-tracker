package application

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"log/slog"

	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// startLink begins a flow that comes back to the phone as a link: it stores a new PKCE verifier under a new
// random state. The link alone is worth nothing, because the exchange also needs the device key.
func startLink(ctx context.Context, store PKCEStore, flow domain.Flow, deviceKey string) (Link, error) {
	verifier, state := newSecret(), newSecret()
	pending := domain.PendingSignIn{Verifier: verifier, Flow: flow, DeviceHash: hash(deviceKey)}
	if err := store.Save(ctx, state, pending, limits.PKCEStateTTL); err != nil {
		return Link{}, fmt.Errorf("%w: save the started flow: %w", domain.ErrUnavailable, err)
	}
	challenge := sha256.Sum256([]byte(verifier))
	return Link{State: state, Challenge: base64.RawURLEncoding.EncodeToString(challenge[:])}, nil
}

// newSecret returns 256 random bits as 43 characters that are safe in a URL.
func newSecret() string {
	b := make([]byte, 32)
	_, _ = rand.Read(b) // never fails: crypto/rand stops the program when the system has no randomness
	return base64.RawURLEncoding.EncodeToString(b)
}

func hash(value string) string {
	sum := sha256.Sum256([]byte(value))
	return hex.EncodeToString(sum[:])
}

// SignUp creates an account with email and password (FR-001).
type SignUp struct {
	provider Provider
	store    PKCEStore
}

// NewSignUp returns the use case.
func NewSignUp(provider Provider, store PKCEStore) *SignUp {
	return &SignUp{provider: provider, store: store}
}

// Execute returns nil without an error when the user must open the confirmation email first.
func (s *SignUp) Execute(ctx context.Context, clientIP string, credentials Credentials, deviceKey string) (*domain.Session, error) {
	link, err := startLink(ctx, s.store, domain.FlowSignUp, deviceKey)
	if err != nil {
		return nil, err
	}
	return s.provider.SignUp(ctx, clientIP, credentials, link)
}

// StartOAuth begins a sign-in with Google or Apple in the browser (FR-001).
type StartOAuth struct {
	provider Provider
	store    PKCEStore
}

// NewStartOAuth returns the use case.
func NewStartOAuth(provider Provider, store PKCEStore) *StartOAuth {
	return &StartOAuth{provider: provider, store: store}
}

// Execute returns the address to open. flow is FlowSignIn or FlowReauth.
func (s *StartOAuth) Execute(ctx context.Context, provider domain.SocialProvider, flow domain.Flow, deviceKey string) (string, error) {
	link, err := startLink(ctx, s.store, flow, deviceKey)
	if err != nil {
		return "", err
	}
	return s.provider.AuthorizeURL(provider, link), nil
}

// RequestReset sends the password reset email (FR-001).
type RequestReset struct {
	provider Provider
	store    PKCEStore
}

// NewRequestReset returns the use case.
func NewRequestReset(provider Provider, store PKCEStore) *RequestReset {
	return &RequestReset{provider: provider, store: store}
}

// Execute fails only when the service is unavailable. Any other refusal of the provider (its limit of emails
// per address counts only existing accounts) is logged and not reported, or it would tell which emails have an
// account.
func (r *RequestReset) Execute(ctx context.Context, clientIP, email, deviceKey string) error {
	link, err := startLink(ctx, r.store, domain.FlowRecovery, deviceKey)
	if err != nil {
		return err
	}
	err = r.provider.SendReset(ctx, clientIP, email, link)
	if err == nil || errors.Is(err, domain.ErrUnavailable) {
		return err
	}
	slog.WarnContext(ctx, "auth: reset email not sent", "error", err)
	return nil
}

// Exchange turns the code of a sign-in link into a session.
type Exchange struct {
	provider Provider
	store    PKCEStore
}

// NewExchange returns the use case.
func NewExchange(provider Provider, store PKCEStore) *Exchange {
	return &Exchange{provider: provider, store: store}
}

// Execute takes the started flow of state, which works once, and checks that the same phone started it: the
// link travels through a custom URL scheme that another app can register too.
func (e *Exchange) Execute(ctx context.Context, clientIP, code, state, deviceKey string) (domain.Session, domain.Flow, error) {
	pending, found, err := e.store.Take(ctx, state)
	if err != nil {
		return domain.Session{}, "", fmt.Errorf("%w: read the started flow: %w", domain.ErrUnavailable, err)
	}
	if !found || subtle.ConstantTimeCompare([]byte(pending.DeviceHash), []byte(hash(deviceKey))) != 1 {
		return domain.Session{}, "", domain.ErrCodeInvalid
	}
	session, err := e.provider.Exchange(ctx, clientIP, code, pending.Verifier)
	if errors.Is(err, domain.ErrRejected) {
		return domain.Session{}, "", fmt.Errorf("%w: %w", domain.ErrCodeInvalid, err)
	}
	if err != nil {
		return domain.Session{}, "", err
	}
	return session, pending.Flow, nil
}
