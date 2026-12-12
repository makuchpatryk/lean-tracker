package infrastructure_test

import (
	"bytes"
	"context"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/internal/account/internal/infrastructure"
)

const (
	userID = "00000000-0000-4000-8000-000000000001"
	key    = "service-role-secret-value"
)

type seen struct {
	method, path, authorization, apikey string
	calls                               int
}

// authServer answers every request with status and records the last one.
func authServer(t *testing.T, status int) (*httptest.Server, *seen) {
	t.Helper()
	got := &seen{}
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		got.calls++
		got.method, got.path = r.Method, r.URL.Path
		got.authorization, got.apikey = r.Header.Get("Authorization"), r.Header.Get("apikey")
		w.WriteHeader(status)
		_, _ = w.Write([]byte(`{"msg":"details the client must not repeat"}`))
	}))
	t.Cleanup(srv.Close)
	return srv, got
}

func TestDeleteUserCallsTheAdminEndpointWithTheServiceRoleKey(t *testing.T) {
	srv, got := authServer(t, http.StatusNoContent)

	err := infrastructure.NewSupabaseAuthAdmin(srv.URL+"/", key).DeleteUser(context.Background(), userID)

	if err != nil {
		t.Fatalf("DeleteUser() = %v", err)
	}
	if got.method != http.MethodDelete || got.path != "/auth/v1/admin/users/"+userID {
		t.Errorf("request = %s %s, want DELETE /auth/v1/admin/users/%s", got.method, got.path, userID)
	}
	if got.authorization != "Bearer "+key || got.apikey != key {
		t.Errorf("headers = %q / %q, want the key as Bearer and apikey", got.authorization, got.apikey)
	}
}

func TestDeleteUserTreats200And204And404AsSuccess(t *testing.T) {
	for _, status := range []int{http.StatusOK, http.StatusNoContent, http.StatusNotFound} {
		srv, _ := authServer(t, status)

		if err := infrastructure.NewSupabaseAuthAdmin(srv.URL, key).DeleteUser(context.Background(), userID); err != nil {
			t.Errorf("status %d: DeleteUser() = %v, want nil", status, err)
		}
	}
}

func TestDeleteUserFailsOnOtherStatusesWithoutLeakingKeyOrBody(t *testing.T) {
	for _, status := range []int{http.StatusUnauthorized, http.StatusForbidden, http.StatusInternalServerError, http.StatusBadGateway} {
		srv, _ := authServer(t, status)

		err := infrastructure.NewSupabaseAuthAdmin(srv.URL, key).DeleteUser(context.Background(), userID)

		if err == nil {
			t.Fatalf("status %d: DeleteUser() = nil, want an error", status)
		}
		if strings.Contains(err.Error(), key) || strings.Contains(err.Error(), "details the client") {
			t.Errorf("status %d: error %q leaks the key or the response body", status, err)
		}
	}
}

func TestDeleteUserErrorOfAnUnreachableServerHasNoKeyAndNoUserID(t *testing.T) {
	srv, _ := authServer(t, http.StatusOK)
	srv.Close()
	var logs bytes.Buffer
	slog.SetDefault(slog.New(slog.NewTextHandler(&logs, nil)))

	err := infrastructure.NewSupabaseAuthAdmin(srv.URL, key).DeleteUser(context.Background(), userID)

	if err == nil {
		t.Fatal("DeleteUser() = nil, want an error")
	}
	for _, leaked := range []string{key, userID} {
		if strings.Contains(err.Error(), leaked) || strings.Contains(logs.String(), leaked) {
			t.Errorf("error %q or log leaks %q", err, leaked)
		}
	}
}

func TestDeleteUserRejectsAnIdThatIsNotAUUIDWithoutCallingAuth(t *testing.T) {
	srv, got := authServer(t, http.StatusOK)

	err := infrastructure.NewSupabaseAuthAdmin(srv.URL, key).DeleteUser(context.Background(), "../admin/users")

	if err == nil || got.calls != 0 {
		t.Fatalf("err = %v, calls = %d, want an error and no request", err, got.calls)
	}
}

func TestNewAuthAdminBuildsTheSupabaseAdapter(t *testing.T) {
	srv, got := authServer(t, http.StatusNoContent)

	admin, err := infrastructure.NewAuthAdmin(infrastructure.ProviderSupabase, srv.URL, key)
	if err != nil {
		t.Fatalf("NewAuthAdmin(supabase) error = %v", err)
	}
	if err := admin.DeleteUser(context.Background(), userID); err != nil || got.path != "/auth/v1/admin/users/"+userID {
		t.Fatalf("DeleteUser() = %v, path %q, want the GoTrue admin endpoint", err, got.path)
	}
}

func TestNewAuthAdminRefusesAnUnknownProvider(t *testing.T) {
	for _, provider := range []string{"", "firebase", "Supabase"} {
		admin, err := infrastructure.NewAuthAdmin(provider, "https://auth.example.com", key)

		if err == nil || admin != nil {
			t.Errorf("NewAuthAdmin(%q) = %v, %v, want an error", provider, admin, err)
		}
	}
}
