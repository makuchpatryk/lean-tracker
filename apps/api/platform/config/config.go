// Package config reads and validates the API's environment (CODE_QUALITY: configuration names live here
// and in the *.example env files).
package config

import (
	"errors"
	"fmt"
	"net/url"
	"strconv"
)

const (
	defaultPort         = "8080"
	defaultAuthAudience = "authenticated"
)

// Config holds the settings the API needs to start. The auth settings are provider-neutral (AD19):
// AUTH_PROVIDER picks the adapters, the rest describes the provider's endpoints.
type Config struct {
	Port        string // PORT, default "8080", must be 1–65535
	DatabaseURL string // DATABASE_URL, required
	// RedisURL is the shared Redis that holds the per-user rate limits (SEC1, SEC2). Can hold a password: never logged.
	RedisURL string // REDIS_URL, required, redis:// or rediss://

	// AuthProvider names the auth provider; the account module builds the matching admin adapter and
	// refuses to start with a provider it does not know (today only "supabase").
	AuthProvider string // AUTH_PROVIDER, required
	AuthJWKSURL  string // AUTH_JWKS_URL, required, absolute http(s) URL of the provider's signing keys
	AuthAudience string // AUTH_AUDIENCE, the required `aud` of access tokens, default "authenticated"
	AuthIssuer   string // AUTH_ISSUER, optional: when set, the `iss` of access tokens must equal it

	// AuthAdminURL is the base URL of the provider's API, used to delete a user (FR-016) and for the sign-in
	// calls (AD22); for supabase the project URL without a path.
	AuthAdminURL string // AUTH_ADMIN_URL, required, absolute http(s) URL
	// AuthAdminKey authorises account deletion at the provider. A secret: only from the environment, never logged.
	AuthAdminKey string // AUTH_ADMIN_KEY, required
	// AuthSecretKey is sent as the `apikey` of the sign-in calls to the provider; with it the provider accepts
	// the address of the user from the API (AD22). For supabase the secret key (sb_secret_...), which gives full
	// access to Auth. A secret: only from the environment, never logged.
	AuthSecretKey string // AUTH_SECRET_KEY, required

	// OFFContact is put into the User-Agent of the calls to Open Food Facts, which asks every client to say
	// who it is. Optional: empty leaves it out.
	OFFContact string // OFF_CONTACT, optional

	// GCPProjectID names the trace in the log lines, so Cloud Logging groups the lines of one request (AD23).
	// Empty (local runs): the lines carry a plain trace_id.
	GCPProjectID string // GCP_PROJECT_ID, optional
	// AppVersion is the image tag (a commit SHA); every log line carries it. Empty leaves it out.
	AppVersion string // APP_VERSION, optional
}

// Load reads the configuration through getenv. The error names every missing or invalid variable and
// never echoes a value (a DSN or URL can hold credentials).
func Load(getenv func(string) string) (Config, error) {
	cfg := Config{
		Port:        getenv("PORT"),
		DatabaseURL: getenv("DATABASE_URL"),
		RedisURL:    getenv("REDIS_URL"),

		AuthProvider:  getenv("AUTH_PROVIDER"),
		AuthJWKSURL:   getenv("AUTH_JWKS_URL"),
		AuthAudience:  getenv("AUTH_AUDIENCE"),
		AuthIssuer:    getenv("AUTH_ISSUER"),
		AuthAdminURL:  getenv("AUTH_ADMIN_URL"),
		AuthAdminKey:  getenv("AUTH_ADMIN_KEY"),
		AuthSecretKey: getenv("AUTH_SECRET_KEY"),

		OFFContact: getenv("OFF_CONTACT"),

		GCPProjectID: getenv("GCP_PROJECT_ID"),
		AppVersion:   getenv("APP_VERSION"),
	}
	if cfg.Port == "" {
		cfg.Port = defaultPort
	}
	if cfg.AuthAudience == "" {
		cfg.AuthAudience = defaultAuthAudience
	}

	var problems []error
	if port, err := strconv.Atoi(cfg.Port); err != nil || port < 1 || port > 65535 {
		problems = append(problems, errors.New("PORT must be a number from 1 to 65535"))
	}
	if cfg.DatabaseURL == "" {
		problems = append(problems, errors.New("DATABASE_URL is required"))
	}
	problems = appendRedisURLProblem(problems, cfg.RedisURL)
	if cfg.AuthProvider == "" {
		problems = append(problems, errors.New("AUTH_PROVIDER is required"))
	}
	problems = appendURLProblem(problems, "AUTH_JWKS_URL", cfg.AuthJWKSURL)
	problems = appendURLProblem(problems, "AUTH_ADMIN_URL", cfg.AuthAdminURL)
	if cfg.AuthAdminKey == "" {
		problems = append(problems, errors.New("AUTH_ADMIN_KEY is required"))
	}
	if cfg.AuthSecretKey == "" {
		problems = append(problems, errors.New("AUTH_SECRET_KEY is required"))
	}
	if err := errors.Join(problems...); err != nil {
		return Config{}, fmt.Errorf("config: %w", err)
	}
	return cfg, nil
}

// appendURLProblem adds a problem when the value of the variable name is empty or not an absolute http(s) URL.
func appendURLProblem(problems []error, name, value string) []error {
	switch {
	case value == "":
		return append(problems, fmt.Errorf("%s is required", name))
	case !isAbsoluteHTTPURL(value):
		return append(problems, fmt.Errorf("%s must be an absolute http(s) URL", name))
	}
	return problems
}

// appendRedisURLProblem adds a problem when REDIS_URL is empty or not a redis:// or rediss:// URL with a host.
func appendRedisURLProblem(problems []error, value string) []error {
	if value == "" {
		return append(problems, errors.New("REDIS_URL is required"))
	}
	u, err := url.Parse(value)
	if err != nil || (u.Scheme != "redis" && u.Scheme != "rediss") || u.Host == "" {
		return append(problems, errors.New("REDIS_URL must be a redis:// or rediss:// URL"))
	}
	return problems
}

func isAbsoluteHTTPURL(raw string) bool {
	u, err := url.Parse(raw)
	return err == nil && (u.Scheme == "http" || u.Scheme == "https") && u.Host != ""
}
