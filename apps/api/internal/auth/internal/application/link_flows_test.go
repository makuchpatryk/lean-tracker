package application_test

import (
	"context"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"testing"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

func TestSignUpWaitsForTheConfirmationAndItsLinkSignsIn(t *testing.T) {
	ctx := context.Background()
	provider, store := &fakeProvider{}, newFakeStore()

	session, err := application.NewSignUp(provider, store).Execute(ctx, clientIP, credentials, deviceKey)

	if err != nil || session != nil {
		t.Fatalf("SignUp = %v, %v, want no session and no error", session, err)
	}
	if store.ttl != limits.PKCEStateTTL {
		t.Errorf("ttl = %v, want %v", store.ttl, limits.PKCEStateTTL)
	}
	provider.session = &domain.Session{UserID: userID}
	got, flow, err := application.NewExchange(provider, store).Execute(ctx, clientIP, "code", provider.link.State, deviceKey)
	if err != nil || flow != domain.FlowSignUp || got.UserID != userID {
		t.Fatalf("Exchange = %+v, %q, %v, want the session of the signup flow", got, flow, err)
	}
	challenge := sha256.Sum256([]byte(provider.verifier))
	if base64.RawURLEncoding.EncodeToString(challenge[:]) != provider.link.Challenge {
		t.Error("the verifier of the exchange does not match the challenge of the start")
	}
}

func TestEveryStartReturnsItsOwnFlow(t *testing.T) {
	ctx := context.Background()
	for _, tc := range []struct {
		want  domain.Flow
		start func(*fakeProvider, *fakeStore) error
	}{
		{domain.FlowSignIn, func(p *fakeProvider, s *fakeStore) error {
			_, err := application.NewStartOAuth(p, s).Execute(ctx, domain.Google, domain.FlowSignIn, deviceKey)
			return err
		}},
		{domain.FlowReauth, func(p *fakeProvider, s *fakeStore) error {
			_, err := application.NewStartOAuth(p, s).Execute(ctx, domain.Apple, domain.FlowReauth, deviceKey)
			return err
		}},
		{domain.FlowRecovery, func(p *fakeProvider, s *fakeStore) error {
			return application.NewRequestReset(p, s).Execute(ctx, clientIP, credentials.Email, deviceKey)
		}},
	} {
		t.Run(string(tc.want), func(t *testing.T) {
			provider, store := &fakeProvider{session: &domain.Session{UserID: userID}}, newFakeStore()
			if err := tc.start(provider, store); err != nil {
				t.Fatal(err)
			}

			_, flow, err := application.NewExchange(provider, store).Execute(ctx, clientIP, "code", provider.link.State, deviceKey)

			if err != nil || flow != tc.want {
				t.Fatalf("Exchange = %q, %v, want %q", flow, err, tc.want)
			}
		})
	}
}

// startedFlow returns an exchange and the state of a flow that deviceKey started.
func startedFlow(t *testing.T, provider *fakeProvider) (*application.Exchange, *fakeStore, string) {
	t.Helper()
	store := newFakeStore()
	if _, err := application.NewStartOAuth(provider, store).Execute(context.Background(), domain.Google, domain.FlowSignIn, deviceKey); err != nil {
		t.Fatal(err)
	}
	return application.NewExchange(provider, store), store, provider.link.State
}

func TestExchangeRefusesAnUnknownState(t *testing.T) {
	provider := &fakeProvider{}

	_, _, err := application.NewExchange(provider, newFakeStore()).Execute(context.Background(), clientIP, "code", "unknown", deviceKey)

	if !errors.Is(err, domain.ErrCodeInvalid) || provider.calls != 0 {
		t.Fatalf("err = %v, provider asked %d times; want ErrCodeInvalid and 0", err, provider.calls)
	}
}

func TestExchangeWorksOnce(t *testing.T) {
	exchange, _, state := startedFlow(t, &fakeProvider{session: &domain.Session{UserID: userID}})
	if _, _, err := exchange.Execute(context.Background(), clientIP, "code", state, deviceKey); err != nil {
		t.Fatal(err)
	}

	_, _, err := exchange.Execute(context.Background(), clientIP, "code", state, deviceKey)

	if !errors.Is(err, domain.ErrCodeInvalid) {
		t.Fatalf("second exchange: err = %v, want ErrCodeInvalid", err)
	}
}

func TestExchangeRefusesALinkStartedOnAnotherDevice(t *testing.T) {
	provider := &fakeProvider{session: &domain.Session{UserID: userID}}
	exchange, _, state := startedFlow(t, provider)

	_, _, err := exchange.Execute(context.Background(), clientIP, "code", state, "the-key-of-an-app-that-caught-the-link")

	if !errors.Is(err, domain.ErrCodeInvalid) || provider.calls != 0 {
		t.Fatalf("err = %v, provider asked %d times; want ErrCodeInvalid and 0", err, provider.calls)
	}
}

func TestExchangeReportsACodeTheProviderRefusesAsInvalid(t *testing.T) {
	exchange, _, state := startedFlow(t, &fakeProvider{err: domain.ErrRejected})

	_, _, err := exchange.Execute(context.Background(), clientIP, "code", state, deviceKey)

	if !errors.Is(err, domain.ErrCodeInvalid) {
		t.Fatalf("err = %v, want ErrCodeInvalid", err)
	}
}

func TestLinkFlowsAreUnavailableWhenTheStoreIsDown(t *testing.T) { // plan Q2
	ctx := context.Background()
	provider, store := &fakeProvider{}, newFakeStore()
	store.err = errDown
	_, signUp := application.NewSignUp(provider, store).Execute(ctx, clientIP, credentials, deviceKey)
	_, start := application.NewStartOAuth(provider, store).Execute(ctx, domain.Google, domain.FlowSignIn, deviceKey)
	reset := application.NewRequestReset(provider, store).Execute(ctx, clientIP, credentials.Email, deviceKey)
	_, _, exchange := application.NewExchange(provider, store).Execute(ctx, clientIP, "code", "state", deviceKey)

	for name, err := range map[string]error{"sign-up": signUp, "oauth start": start, "reset": reset, "exchange": exchange} {
		if !errors.Is(err, domain.ErrUnavailable) {
			t.Errorf("%s: err = %v, want ErrUnavailable", name, err)
		}
	}
	if provider.calls != 0 {
		t.Errorf("provider asked %d times, want 0", provider.calls)
	}
}

func TestRequestResetHidesWhetherTheEmailHasAnAccount(t *testing.T) {
	for _, refusal := range []error{domain.ErrRateLimited, domain.ErrRejected, domain.ErrAccountGone} {
		err := application.NewRequestReset(&fakeProvider{err: refusal}, newFakeStore()).Execute(context.Background(), clientIP, credentials.Email, deviceKey)
		if err != nil {
			t.Errorf("provider answered %v: err = %v, want nil", refusal, err)
		}
	}
	err := application.NewRequestReset(&fakeProvider{err: domain.ErrUnavailable}, newFakeStore()).Execute(context.Background(), clientIP, credentials.Email, deviceKey)
	if !errors.Is(err, domain.ErrUnavailable) {
		t.Errorf("provider down: err = %v, want ErrUnavailable", err)
	}
}
