package config_test

import (
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/internal/platform/config"
)

const (
	dsn     = "postgres://localhost:5432/db"
	jwksURL = "https://example.supabase.co/auth/v1/.well-known/jwks.json"
	baseURL = "https://example.supabase.co"
	svcKey  = "service-role-key-value"
)

// base returns the minimal valid environment, with the given overrides; an empty value removes the variable.
func base(overrides map[string]string) map[string]string {
	vars := map[string]string{
		"DATABASE_URL": dsn, "SUPABASE_JWKS_URL": jwksURL, "SUPABASE_URL": baseURL, "SUPABASE_SERVICE_ROLE_KEY": svcKey,
	}
	for k, v := range overrides {
		if v == "" {
			delete(vars, k)
			continue
		}
		vars[k] = v
	}
	return vars
}

func env(vars map[string]string) func(string) string {
	return func(key string) string { return vars[key] }
}

func TestLoad(t *testing.T) {
	tests := []struct {
		name     string
		vars     map[string]string
		wantPort string
		wantErr  []string // variable names the error must mention
	}{
		{name: "all set", vars: base(map[string]string{"PORT": "9000"}), wantPort: "9000"},
		{name: "port unset defaults to 8080", vars: base(nil), wantPort: "8080"},
		{name: "missing DATABASE_URL", vars: base(map[string]string{"DATABASE_URL": ""}), wantErr: []string{"DATABASE_URL"}},
		{name: "missing SUPABASE_JWKS_URL", vars: base(map[string]string{"SUPABASE_JWKS_URL": ""}), wantErr: []string{"SUPABASE_JWKS_URL"}},
		{name: "JWKS URL without scheme", vars: base(map[string]string{"SUPABASE_JWKS_URL": "example.supabase.co/jwks"}), wantErr: []string{"SUPABASE_JWKS_URL"}},
		{name: "JWKS URL with a non-http scheme", vars: base(map[string]string{"SUPABASE_JWKS_URL": "ftp://example.supabase.co/jwks"}), wantErr: []string{"SUPABASE_JWKS_URL"}},
		{name: "missing SUPABASE_URL", vars: base(map[string]string{"SUPABASE_URL": ""}), wantErr: []string{"SUPABASE_URL"}},
		{name: "SUPABASE_URL without scheme", vars: base(map[string]string{"SUPABASE_URL": "example.supabase.co"}), wantErr: []string{"SUPABASE_URL"}},
		{name: "missing SUPABASE_SERVICE_ROLE_KEY", vars: base(map[string]string{"SUPABASE_SERVICE_ROLE_KEY": ""}), wantErr: []string{"SUPABASE_SERVICE_ROLE_KEY"}},
		{name: "port is not a number", vars: base(map[string]string{"PORT": "abc"}), wantErr: []string{"PORT"}},
		{name: "port above 65535", vars: base(map[string]string{"PORT": "70000"}), wantErr: []string{"PORT"}},
		{
			name:    "every problem is reported",
			vars:    map[string]string{"PORT": "0"},
			wantErr: []string{"PORT", "DATABASE_URL", "SUPABASE_JWKS_URL", "SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY"},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			cfg, err := config.Load(env(tt.vars))

			if len(tt.wantErr) == 0 {
				if err != nil {
					t.Fatalf("Load() error = %v, want nil", err)
				}
				if cfg.Port != tt.wantPort || cfg.DatabaseURL != dsn || cfg.SupabaseJWKSURL != jwksURL ||
					cfg.SupabaseURL != baseURL || cfg.SupabaseServiceRoleKey != svcKey {
					t.Fatalf("Load() = %+v, want port %s and the given URLs", cfg, tt.wantPort)
				}
				return
			}
			if err == nil {
				t.Fatalf("Load() error = nil, want one naming %v", tt.wantErr)
			}
			for _, name := range tt.wantErr {
				if !strings.Contains(err.Error(), name) {
					t.Errorf("error %q does not name %s", err, name)
				}
			}
		})
	}
}

func TestLoadErrorNeverContainsValues(t *testing.T) {
	_, err := config.Load(env(map[string]string{
		"PORT":                      "not-a-port-secret",
		"DATABASE_URL":              "",
		"SUPABASE_JWKS_URL":         "s3cret-not-a-url",
		"SUPABASE_URL":              "s3cret-also-not-a-url",
		"SUPABASE_SERVICE_ROLE_KEY": "",
	}))
	if err == nil {
		t.Fatal("Load() error = nil, want an error")
	}
	for _, leaked := range []string{"not-a-port-secret", "s3cret-not-a-url", "s3cret-also-not-a-url"} {
		if strings.Contains(err.Error(), leaked) {
			t.Errorf("error %q echoes the value %q", err, leaked)
		}
	}
}

func TestLoadDatabaseURL(t *testing.T) {
	const url = "postgres://u:secret@h/db" //nolint:gosec // G101: a fake URL, not a credential
	got, err := config.LoadDatabaseURL(env(map[string]string{"DATABASE_URL": url}))
	if err != nil || got != url {
		t.Errorf("got %q, %v, want the URL", got, err)
	}
	// Only DATABASE_URL is needed: no JWKS URL, no port.
	_, err = config.LoadDatabaseURL(env(nil))
	if err == nil || !strings.Contains(err.Error(), "DATABASE_URL is required") {
		t.Errorf("missing URL: err = %v, want it to name DATABASE_URL", err)
	}
}
