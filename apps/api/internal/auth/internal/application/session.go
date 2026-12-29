package application

import (
	"context"
	"errors"
	"fmt"

	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
)

// Refresh exchanges a refresh token for a new session.
type Refresh struct{ provider Provider }

// NewRefresh returns the use case.
func NewRefresh(provider Provider) *Refresh { return &Refresh{provider: provider} }

// Execute ends the session (ErrSessionEnded, ErrAccountGone) only when the provider clearly refused the token.
// Any other failure keeps it, so a user is not signed out because the network or the provider is down.
func (r *Refresh) Execute(ctx context.Context, clientIP, refreshToken string) (domain.Session, error) {
	session, err := r.provider.Refresh(ctx, clientIP, refreshToken)
	if errors.Is(err, domain.ErrRejected) {
		return domain.Session{}, fmt.Errorf("%w: %w", domain.ErrSessionEnded, err)
	}
	return session, err
}

// SetPassword stores a new password of the signed-in user (FR-001).
type SetPassword struct{ provider Provider }

// NewSetPassword returns the use case.
func NewSetPassword(provider Provider) *SetPassword { return &SetPassword{provider: provider} }

// Execute changes the password of the user of accessToken.
func (s *SetPassword) Execute(ctx context.Context, clientIP, accessToken, password string) error {
	return s.provider.SetPassword(ctx, clientIP, accessToken, password)
}

// SignOut ends the session of one phone (UF-006).
type SignOut struct{ provider Provider }

// NewSignOut returns the use case.
func NewSignOut(provider Provider) *SignOut { return &SignOut{provider: provider} }

// Execute treats a session that is already gone as signed out.
func (s *SignOut) Execute(ctx context.Context, clientIP, accessToken string) error {
	err := s.provider.SignOut(ctx, clientIP, accessToken)
	if errors.Is(err, domain.ErrSessionEnded) || errors.Is(err, domain.ErrAccountGone) || errors.Is(err, domain.ErrRejected) {
		return nil
	}
	return err
}
