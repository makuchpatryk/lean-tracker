package infrastructure

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/google/uuid"

	"example.com/lean-tracker/apps/api/internal/account/internal/application"
)

const authAdminTimeout = 10 * time.Second

// ProviderSupabase is the AUTH_PROVIDER value of Supabase Auth (GoTrue).
const ProviderSupabase = "supabase"

// NewAuthAdmin returns the admin adapter of the auth provider named by AUTH_PROVIDER, for the admin API
// at adminURL with adminKey. An unknown provider is an error, so the API does not start with it. A new
// provider is a new adapter and a new case here (AD19).
func NewAuthAdmin(provider, adminURL, adminKey string) (application.AuthAdmin, error) {
	switch provider {
	case ProviderSupabase:
		return NewSupabaseAuthAdmin(adminURL, adminKey), nil
	default:
		return nil, fmt.Errorf("account: AUTH_PROVIDER is not supported (supported: %s)", ProviderSupabase)
	}
}

// SupabaseAuthAdmin implements application.AuthAdmin with the GoTrue admin API of Supabase Auth:
// DELETE {AUTH_ADMIN_URL}/auth/v1/admin/users/{id}, authorised by the service-role key (FR-016).
// The key is a secret: it is sent in headers only and appears in no error and no log line.
type SupabaseAuthAdmin struct {
	baseURL string
	key     string
	client  *http.Client
}

// NewSupabaseAuthAdmin returns a client for the project at baseURL (no path) using the service-role key.
func NewSupabaseAuthAdmin(baseURL, serviceRoleKey string) *SupabaseAuthAdmin {
	return &SupabaseAuthAdmin{
		baseURL: strings.TrimRight(baseURL, "/"),
		key:     serviceRoleKey,
		client:  &http.Client{Timeout: authAdminTimeout},
	}
}

var _ application.AuthAdmin = (*SupabaseAuthAdmin)(nil)

// DeleteUser implements application.AuthAdmin. 200/204 and 404 (the user is already gone, for example
// after an earlier attempt) are success; anything else is an error that names the status only.
func (a *SupabaseAuthAdmin) DeleteUser(ctx context.Context, userID string) error {
	id, err := uuid.Parse(userID) // the id goes into a URL path: only a UUID may
	if err != nil {
		return errors.New("auth admin: user id is not a UUID")
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodDelete, a.baseURL+"/auth/v1/admin/users/"+id.String(), http.NoBody)
	if err != nil {
		return errors.New("auth admin: build request")
	}
	req.Header.Set("Authorization", "Bearer "+a.key)
	req.Header.Set("apikey", a.key) // the hosted gateway routes on it; the local one ignores it
	resp, err := a.client.Do(req)
	if err != nil {
		// *url.Error carries the URL; report only its cause (timeout, refused, ...).
		var urlErr *url.Error
		if errors.As(err, &urlErr) {
			err = urlErr.Err
		}
		return fmt.Errorf("auth admin: request failed: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()
	_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, 4096))
	switch {
	case resp.StatusCode >= 200 && resp.StatusCode < 300, resp.StatusCode == http.StatusNotFound:
		return nil
	default:
		return fmt.Errorf("auth admin: unexpected status %d", resp.StatusCode)
	}
}
