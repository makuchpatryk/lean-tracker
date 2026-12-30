package config_test

import (
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/platform/config"
)

const (
	authKey  = "secret-key-value"
	dsn      = "postgres://localhost:5432/db"
	provider = "supabase"
	jwksURL  = "https://example.supabase.co/auth/v1/.well-known/jwks.json"
	adminURL = "https://example.supabase.co"
	adminKey = "admin-key-value"
	redisURL = "rediss://example.upstash.io:6379" // no password in the fixture: Load checks only scheme and host
)

// base returns the minimal valid environment, with the given overrides; an empty value removes the variable.
func base(overrides map[string]string) map[string]string {
	vars := map[string]string{
		"DATABASE_URL": dsn, "AUTH_PROVIDER": provider, "AUTH_JWKS_URL": jwksURL,
		"AUTH_ADMIN_URL": adminURL, "AUTH_ADMIN_KEY": adminKey, "AUTH_SECRET_KEY": authKey, "REDIS_URL": redisURL,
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
		{name: "missing AUTH_PROVIDER", vars: base(map[string]string{"AUTH_PROVIDER": ""}), wantErr: []string{"AUTH_PROVIDER"}},
		{name: "missing AUTH_JWKS_URL", vars: base(map[string]string{"AUTH_JWKS_URL": ""}), wantErr: []string{"AUTH_JWKS_URL"}},
		{name: "JWKS URL without scheme", vars: base(map[string]string{"AUTH_JWKS_URL": "example.supabase.co/jwks"}), wantErr: []string{"AUTH_JWKS_URL"}},
		{name: "JWKS URL with a non-http scheme", vars: base(map[string]string{"AUTH_JWKS_URL": "ftp://example.supabase.co/jwks"}), wantErr: []string{"AUTH_JWKS_URL"}},
		{name: "missing AUTH_ADMIN_URL", vars: base(map[string]string{"AUTH_ADMIN_URL": ""}), wantErr: []string{"AUTH_ADMIN_URL"}},
		{name: "AUTH_ADMIN_URL without scheme", vars: base(map[string]string{"AUTH_ADMIN_URL": "example.supabase.co"}), wantErr: []string{"AUTH_ADMIN_URL"}},
		{name: "missing AUTH_ADMIN_KEY", vars: base(map[string]string{"AUTH_ADMIN_KEY": ""}), wantErr: []string{"AUTH_ADMIN_KEY"}},
		{name: "missing AUTH_SECRET_KEY", vars: base(map[string]string{"AUTH_SECRET_KEY": ""}), wantErr: []string{"AUTH_SECRET_KEY"}},
		{name: "missing REDIS_URL", vars: base(map[string]string{"REDIS_URL": ""}), wantErr: []string{"REDIS_URL"}},
		{name: "plain redis scheme is allowed", vars: base(map[string]string{"REDIS_URL": "redis://localhost:6379"}), wantPort: "8080"},
		{name: "REDIS_URL with an http scheme", vars: base(map[string]string{"REDIS_URL": "http://localhost:6379"}), wantErr: []string{"REDIS_URL"}},
		{name: "REDIS_URL without a host", vars: base(map[string]string{"REDIS_URL": "redis://"}), wantErr: []string{"REDIS_URL"}},
		{name: "port is not a number", vars: base(map[string]string{"PORT": "abc"}), wantErr: []string{"PORT"}},
		{name: "port above 65535", vars: base(map[string]string{"PORT": "70000"}), wantErr: []string{"PORT"}},
		{
			name:    "every problem is reported",
			vars:    map[string]string{"PORT": "0"},
			wantErr: []string{"PORT", "DATABASE_URL", "REDIS_URL", "AUTH_PROVIDER", "AUTH_JWKS_URL", "AUTH_ADMIN_URL", "AUTH_ADMIN_KEY", "AUTH_SECRET_KEY"},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			cfg, err := config.Load(env(tt.vars))

			if len(tt.wantErr) == 0 {
				if err != nil {
					t.Fatalf("Load() error = %v, want nil", err)
				}
				if cfg.Port != tt.wantPort || cfg.DatabaseURL != dsn || cfg.AuthProvider != provider ||
					cfg.AuthJWKSURL != jwksURL || cfg.AuthAdminURL != adminURL || cfg.AuthAdminKey != adminKey || cfg.AuthSecretKey != authKey || cfg.RedisURL == "" {
					t.Fatalf("Load() = %+v, want port %s and the given values", cfg, tt.wantPort)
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

func TestLoadAudienceDefaultsToAuthenticatedAndIssuerIsOptional(t *testing.T) {
	cfg, err := config.Load(env(base(nil)))

	if err != nil || cfg.AuthAudience != "authenticated" || cfg.AuthIssuer != "" {
		t.Fatalf("Load() = audience %q issuer %q err %v, want authenticated, empty, nil", cfg.AuthAudience, cfg.AuthIssuer, err)
	}
}

func TestLoadTakesAudienceAndIssuerFromTheEnvironment(t *testing.T) {
	const issuer = "https://auth.example.com"
	cfg, err := config.Load(env(base(map[string]string{"AUTH_AUDIENCE": "lean-tracker", "AUTH_ISSUER": issuer})))

	if err != nil || cfg.AuthAudience != "lean-tracker" || cfg.AuthIssuer != issuer {
		t.Fatalf("Load() = audience %q issuer %q err %v, want the given values", cfg.AuthAudience, cfg.AuthIssuer, err)
	}
}

func TestLoadErrorNeverContainsValues(t *testing.T) {
	_, err := config.Load(env(map[string]string{
		"PORT":           "not-a-port-secret",
		"DATABASE_URL":   "",
		"AUTH_JWKS_URL":  "s3cret-not-a-url",
		"AUTH_ADMIN_URL": "s3cret-also-not-a-url",
		"AUTH_ADMIN_KEY": "",
		"REDIS_URL":      "http://s3cret-redis-password@host",
	}))
	if err == nil {
		t.Fatal("Load() error = nil, want an error")
	}
	for _, leaked := range []string{"not-a-port-secret", "s3cret-not-a-url", "s3cret-also-not-a-url", "s3cret-redis-password"} {
		if strings.Contains(err.Error(), leaked) {
			t.Errorf("error %q echoes the value %q", err, leaked)
		}
	}
}

func TestLoadOFFContactIsOptional(t *testing.T) {
	cfg, err := config.Load(env(base(nil)))
	if err != nil || cfg.OFFContact != "" {
		t.Fatalf("Load() = contact %q err %v, want empty, nil", cfg.OFFContact, err)
	}
	cfg, err = config.Load(env(base(map[string]string{"OFF_CONTACT": "owner@example.com"})))
	if err != nil || cfg.OFFContact != "owner@example.com" {
		t.Fatalf("Load() = contact %q err %v, want the given value", cfg.OFFContact, err)
	}
}

func TestLoadProjectAndVersionAreOptional(t *testing.T) {
	cfg, err := config.Load(env(base(nil)))
	if err != nil || cfg.GCPProjectID != "" || cfg.AppVersion != "" {
		t.Fatalf("Load() = project %q version %q err %v, want empty, empty, nil", cfg.GCPProjectID, cfg.AppVersion, err)
	}
	cfg, err = config.Load(env(base(map[string]string{"GCP_PROJECT_ID": "my-project", "APP_VERSION": "8574643"})))
	if err != nil || cfg.GCPProjectID != "my-project" || cfg.AppVersion != "8574643" {
		t.Fatalf("Load() = project %q version %q err %v, want the given values", cfg.GCPProjectID, cfg.AppVersion, err)
	}
}
