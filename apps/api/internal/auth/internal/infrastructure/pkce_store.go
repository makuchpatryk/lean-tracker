// Package infrastructure holds the store of started sign-ins; the adapter of the auth provider is in gotrue.
package infrastructure

import (
	"context"
	"encoding/json"
	"errors"
	"time"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
)

// KeyValues keeps expiring values shared by all instances of the API; *ratelimit.Limiter satisfies it.
type KeyValues interface {
	Put(ctx context.Context, key, value string, ttl time.Duration) (bool, error)
	Take(ctx context.Context, key string) (string, bool, error)
}

// PKCEStore implements application.PKCEStore on KeyValues, one key per state.
type PKCEStore struct{ values KeyValues }

// NewPKCEStore returns the store.
func NewPKCEStore(values KeyValues) *PKCEStore { return &PKCEStore{values: values} }

var _ application.PKCEStore = (*PKCEStore)(nil)

// pendingJSON is the stored form of a domain.PendingSignIn.
type pendingJSON struct {
	Verifier   string `json:"verifier"`
	Flow       string `json:"flow"`
	DeviceHash string `json:"device_hash"`
}

func pkceKey(state string) string { return "pkce:" + state }

// Save implements application.PKCEStore.
func (s *PKCEStore) Save(ctx context.Context, state string, pending domain.PendingSignIn, ttl time.Duration) error {
	value, err := json.Marshal(pendingJSON{Verifier: pending.Verifier, Flow: string(pending.Flow), DeviceHash: pending.DeviceHash})
	if err != nil {
		return errors.New("pkce store: encode")
	}
	stored, err := s.values.Put(ctx, pkceKey(state), string(value), ttl)
	if err != nil {
		return err
	}
	if !stored {
		return errors.New("pkce store: state already used")
	}
	return nil
}

// Take implements application.PKCEStore.
func (s *PKCEStore) Take(ctx context.Context, state string) (domain.PendingSignIn, bool, error) {
	value, found, err := s.values.Take(ctx, pkceKey(state))
	if err != nil || !found {
		return domain.PendingSignIn{}, false, err
	}
	var stored pendingJSON
	if err := json.Unmarshal([]byte(value), &stored); err != nil {
		return domain.PendingSignIn{}, false, errors.New("pkce store: decode") // the cause could echo the verifier
	}
	return domain.PendingSignIn{Verifier: stored.Verifier, Flow: domain.Flow(stored.Flow), DeviceHash: stored.DeviceHash}, true, nil
}
