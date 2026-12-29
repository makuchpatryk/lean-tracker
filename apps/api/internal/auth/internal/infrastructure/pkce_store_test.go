package infrastructure_test

import (
	"context"
	"errors"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
	"example.com/lean-tracker/apps/api/internal/auth/internal/infrastructure"
)

// memory is KeyValues without expiry.
type memory map[string]string

func (m memory) Put(_ context.Context, key, value string, _ time.Duration) (bool, error) {
	if _, taken := m[key]; taken {
		return false, nil
	}
	m[key] = value
	return true, nil
}

func (m memory) Take(_ context.Context, key string) (string, bool, error) {
	value, found := m[key]
	delete(m, key)
	return value, found, nil
}

func TestPKCEStoreReturnsAFlowOnce(t *testing.T) {
	store := infrastructure.NewPKCEStore(memory{})
	want := domain.PendingSignIn{Verifier: "verifier", Flow: domain.FlowRecovery, DeviceHash: "hash"}
	if err := store.Save(context.Background(), "state", want, time.Minute); err != nil {
		t.Fatal(err)
	}

	got, found, err := store.Take(context.Background(), "state")
	if err != nil || !found || got != want {
		t.Fatalf("first Take() = %+v, %v, %v, want %+v", got, found, err, want)
	}
	if _, found, err := store.Take(context.Background(), "state"); err != nil || found {
		t.Fatalf("second Take() found = %v, %v, want nothing", found, err)
	}
}

func TestPKCEStoreRefusesAStateInUse(t *testing.T) {
	store := infrastructure.NewPKCEStore(memory{})
	if err := store.Save(context.Background(), "state", domain.PendingSignIn{Verifier: "first"}, time.Minute); err != nil {
		t.Fatal(err)
	}

	if err := store.Save(context.Background(), "state", domain.PendingSignIn{Verifier: "second"}, time.Minute); err == nil {
		t.Fatal("err = nil, want a refusal")
	}
}

func TestPKCEStoreErrorDoesNotEchoTheStoredValue(t *testing.T) {
	_, _, err := infrastructure.NewPKCEStore(memory{"pkce:state": "secret-verifier"}).Take(context.Background(), "state")

	if err == nil || strings.Contains(err.Error(), "secret-verifier") {
		t.Fatalf("err = %v, want an error without the value", err)
	}
	if errors.Unwrap(err) != nil {
		t.Errorf("err wraps %v, which can echo the value", errors.Unwrap(err))
	}
}
