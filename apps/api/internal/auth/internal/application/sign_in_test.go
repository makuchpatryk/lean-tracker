package application_test

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

func TestSignInRefusesAnAccountOverItsLimitWithoutAskingTheProvider(t *testing.T) {
	provider, limiter := &fakeProvider{session: &domain.Session{UserID: userID}}, newFakeLimiter()
	signIn := application.NewSignIn(provider, limiter)
	for i := range limits.LoginAttemptsPerAccount {
		// Another address and another spelling of the same email each time: still one account.
		spelled := application.Credentials{Email: " User@Example.com ", Password: "password"}
		if _, err := signIn.Execute(context.Background(), fmt.Sprintf("203.0.113.%d", i), spelled); err != nil {
			t.Fatalf("attempt %d: %v", i+1, err)
		}
	}

	_, err := signIn.Execute(context.Background(), "198.51.100.1", credentials)

	if !errors.Is(err, domain.ErrRateLimited) || provider.calls != limits.LoginAttemptsPerAccount {
		t.Fatalf("err = %v, provider asked %d times; want ErrRateLimited and %d", err, provider.calls, limits.LoginAttemptsPerAccount)
	}
	if len(limiter.windows) != 1 || !limiter.windows[limits.LoginWindow] {
		t.Errorf("windows = %v, want only %v", limiter.windows, limits.LoginWindow)
	}
}

func TestSignInRefusesAnAddressOverItsLimitAndSparesTheAccounts(t *testing.T) {
	provider, limiter := &fakeProvider{session: &domain.Session{UserID: userID}}, newFakeLimiter()
	signIn := application.NewSignIn(provider, limiter)
	for i := range limits.LoginAttemptsPerIP {
		other := application.Credentials{Email: fmt.Sprintf("user%d@example.com", i), Password: "password"}
		if _, err := signIn.Execute(context.Background(), clientIP, other); err != nil {
			t.Fatalf("attempt %d: %v", i+1, err)
		}
	}

	_, err := signIn.Execute(context.Background(), clientIP, credentials)

	if !errors.Is(err, domain.ErrRateLimited) || provider.calls != limits.LoginAttemptsPerIP {
		t.Fatalf("err = %v, provider asked %d times; want ErrRateLimited and %d", err, provider.calls, limits.LoginAttemptsPerIP)
	}
	if _, err := signIn.Execute(context.Background(), "198.51.100.1", credentials); err != nil {
		t.Errorf("the same account from another address: %v, want signed in", err)
	}
}

func TestSignInKeepsTheEmailOutOfTheLimiterKeys(t *testing.T) {
	limiter := newFakeLimiter()

	_, _ = application.NewSignIn(&fakeProvider{}, limiter).Execute(context.Background(), clientIP, credentials)

	if len(limiter.counts) != 2 {
		t.Errorf("keys = %d, want one for the address and one for the account", len(limiter.counts))
	}
	for key := range limiter.counts {
		if strings.Contains(key, "@") || strings.Contains(key, "user") {
			t.Errorf("key %q holds the email", key)
		}
	}
}

func TestSignInWorksWhenAttemptsCannotBeCounted(t *testing.T) { // analysis Q10
	provider, limiter := &fakeProvider{session: &domain.Session{UserID: userID}}, newFakeLimiter()
	limiter.err = errDown

	session, err := application.NewSignIn(provider, limiter).Execute(context.Background(), clientIP, credentials)

	if err != nil || session.UserID != userID {
		t.Fatalf("Execute() = %+v, %v, want signed in", session, err)
	}
}

func TestSignInPassesTheProviderErrorOn(t *testing.T) {
	for _, want := range []error{domain.ErrWrongCredentials, domain.ErrEmailNotConfirmed, domain.ErrUnavailable} {
		_, err := application.NewSignIn(&fakeProvider{err: want}, newFakeLimiter()).Execute(context.Background(), clientIP, credentials)
		if !errors.Is(err, want) {
			t.Errorf("err = %v, want %v", err, want)
		}
	}
}
