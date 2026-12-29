package application

import (
	"context"
	"log/slog"
	"strings"

	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// SignIn signs a user in with email and password (FR-001) behind a limit of attempts per network address and
// per account.
type SignIn struct {
	provider Provider
	limiter  LoginLimiter
}

// NewSignIn returns the use case.
func NewSignIn(provider Provider, limiter LoginLimiter) *SignIn {
	return &SignIn{provider: provider, limiter: limiter}
}

// Execute counts the attempt before the provider is asked, successful ones too. The address goes first, so an
// address over its limit cannot use up the attempts of an account.
func (s *SignIn) Execute(ctx context.Context, clientIP string, credentials Credentials) (domain.Session, error) {
	if clientIP != "" && !s.allowed(ctx, "login-ip:"+clientIP, limits.LoginAttemptsPerIP) {
		return domain.Session{}, domain.ErrRateLimited
	}
	if !s.allowed(ctx, "login-account:"+accountKey(credentials.Email), limits.LoginAttemptsPerAccount) {
		return domain.Session{}, domain.ErrRateLimited
	}
	return s.provider.SignIn(ctx, clientIP, credentials)
}

// allowed lets the attempt through when it cannot be counted: a broken limiter must not lock everybody out,
// and the provider's own limits still apply.
func (s *SignIn) allowed(ctx context.Context, key string, limit int) bool {
	ok, err := s.limiter.Allow(ctx, key, limit, limits.LoginWindow)
	if err != nil {
		slog.WarnContext(ctx, "auth: sign-in attempt not counted", "error", err)
		return true
	}
	return ok
}

// accountKey names an account without its address: the hash of the normalized email.
func accountKey(email string) string { return hash(strings.ToLower(strings.TrimSpace(email))) }
