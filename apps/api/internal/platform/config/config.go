// Package config reads and validates the API's environment (CODE_QUALITY: configuration names live here
// and in the *.example env files).
package config

import (
	"errors"
	"fmt"
	"net/url"
	"strconv"
)

const defaultPort = "8080"

// Config holds the settings the API needs to start.
type Config struct {
	Port            string // PORT, default "8080", must be 1–65535
	DatabaseURL     string // DATABASE_URL, required
	SupabaseJWKSURL string // SUPABASE_JWKS_URL, required, absolute http(s) URL

	// SupabaseURL is the project URL without a path; the Auth admin API is {SUPABASE_URL}/auth/v1/admin (FR-016).
	SupabaseURL string // SUPABASE_URL, required, absolute http(s) URL
	// SupabaseServiceRoleKey authorises account deletion in Auth. A secret: only from the environment, never logged.
	SupabaseServiceRoleKey string // SUPABASE_SERVICE_ROLE_KEY, required
}

// Load reads the configuration through getenv. The error names every missing or invalid variable and
// never echoes a value (a DSN or URL can hold credentials).
func Load(getenv func(string) string) (Config, error) {
	cfg := Config{
		Port:            getenv("PORT"),
		DatabaseURL:     getenv("DATABASE_URL"),
		SupabaseJWKSURL: getenv("SUPABASE_JWKS_URL"),

		SupabaseURL:            getenv("SUPABASE_URL"),
		SupabaseServiceRoleKey: getenv("SUPABASE_SERVICE_ROLE_KEY"),
	}
	if cfg.Port == "" {
		cfg.Port = defaultPort
	}

	var problems []error
	if port, err := strconv.Atoi(cfg.Port); err != nil || port < 1 || port > 65535 {
		problems = append(problems, errors.New("PORT must be a number from 1 to 65535"))
	}
	if cfg.DatabaseURL == "" {
		problems = append(problems, errors.New("DATABASE_URL is required"))
	}
	switch {
	case cfg.SupabaseJWKSURL == "":
		problems = append(problems, errors.New("SUPABASE_JWKS_URL is required"))
	case !isAbsoluteHTTPURL(cfg.SupabaseJWKSURL):
		problems = append(problems, errors.New("SUPABASE_JWKS_URL must be an absolute http(s) URL"))
	}
	switch {
	case cfg.SupabaseURL == "":
		problems = append(problems, errors.New("SUPABASE_URL is required"))
	case !isAbsoluteHTTPURL(cfg.SupabaseURL):
		problems = append(problems, errors.New("SUPABASE_URL must be an absolute http(s) URL"))
	}
	if cfg.SupabaseServiceRoleKey == "" {
		problems = append(problems, errors.New("SUPABASE_SERVICE_ROLE_KEY is required"))
	}
	if err := errors.Join(problems...); err != nil {
		return Config{}, fmt.Errorf("config: %w", err)
	}
	return cfg, nil
}

// LoadDatabaseURL reads only DATABASE_URL, for command line tools such as offsync that need the
// database and nothing else of the API's environment. The error never echoes the value.
func LoadDatabaseURL(getenv func(string) string) (string, error) {
	url := getenv("DATABASE_URL")
	if url == "" {
		return "", errors.New("config: DATABASE_URL is required")
	}
	return url, nil
}

func isAbsoluteHTTPURL(raw string) bool {
	u, err := url.Parse(raw)
	return err == nil && (u.Scheme == "http" || u.Scheme == "https") && u.Host != ""
}
