package application_test

import (
	"context"
	"errors"
	"time"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
)

const (
	userID    = "0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11"
	clientIP  = "203.0.113.7"
	deviceKey = "device-key-of-the-phone-that-started-it"
)

var (
	errDown     = errors.New("redis down")
	credentials = application.Credentials{Email: "user@example.com", Password: "password"}
)

// fakeProvider answers every call with session and err and records what it was asked.
type fakeProvider struct {
	session  *domain.Session
	err      error
	calls    int
	link     application.Link
	verifier string
}

func (f *fakeProvider) answer() (domain.Session, error) {
	f.calls++
	if f.err != nil || f.session == nil {
		return domain.Session{}, f.err
	}
	return *f.session, nil
}

func (f *fakeProvider) SignUp(_ context.Context, _ string, _ application.Credentials, link application.Link) (*domain.Session, error) {
	f.calls++
	f.link = link
	return f.session, f.err
}

func (f *fakeProvider) SignIn(context.Context, string, application.Credentials) (domain.Session, error) {
	return f.answer()
}

func (f *fakeProvider) AuthorizeURL(provider domain.SocialProvider, link application.Link) string {
	f.link = link
	return "https://auth.example.com/authorize?provider=" + string(provider)
}

func (f *fakeProvider) Exchange(_ context.Context, _, _, verifier string) (domain.Session, error) {
	f.verifier = verifier
	return f.answer()
}

func (f *fakeProvider) Refresh(context.Context, string, string) (domain.Session, error) {
	return f.answer()
}

func (f *fakeProvider) SendReset(_ context.Context, _, _ string, link application.Link) error {
	f.calls++
	f.link = link
	return f.err
}

func (f *fakeProvider) SetPassword(context.Context, string, string, string) error {
	f.calls++
	return f.err
}

func (f *fakeProvider) SignOut(context.Context, string, string) error {
	f.calls++
	return f.err
}

// fakeStore is a PKCEStore in memory; err stands for a Redis that is down.
type fakeStore struct {
	pending map[string]domain.PendingSignIn
	ttl     time.Duration
	err     error
}

func newFakeStore() *fakeStore { return &fakeStore{pending: map[string]domain.PendingSignIn{}} }

func (f *fakeStore) Save(_ context.Context, state string, pending domain.PendingSignIn, ttl time.Duration) error {
	if f.err != nil {
		return f.err
	}
	f.pending[state], f.ttl = pending, ttl
	return nil
}

func (f *fakeStore) Take(_ context.Context, state string) (domain.PendingSignIn, bool, error) {
	pending, found := f.pending[state]
	delete(f.pending, state)
	return pending, found && f.err == nil, f.err
}

// fakeLimiter counts per key without a window; err stands for a Redis that is down.
type fakeLimiter struct {
	counts  map[string]int
	windows map[time.Duration]bool
	err     error
}

func newFakeLimiter() *fakeLimiter {
	return &fakeLimiter{counts: map[string]int{}, windows: map[time.Duration]bool{}}
}

func (f *fakeLimiter) Allow(_ context.Context, key string, limit int, window time.Duration) (bool, error) {
	if f.err != nil {
		return false, f.err
	}
	f.counts[key]++
	f.windows[window] = true
	return f.counts[key] <= limit, nil
}
