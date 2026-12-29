// Package testdb gives Go tests the URL of the Postgres they run against. It is test support only:
// production code never imports it.
package testdb

import (
	"os"
	"testing"
)

// URL returns TEST_DATABASE_URL. When it is unset the test is skipped, so a plain `make test` stays
// database-free. When REQUIRE_TEST_DB=1 (CI, `make test-go-db`) an unset URL fails the test instead,
// so the database tests can never be skipped silently.
func URL(t testing.TB) string {
	t.Helper()
	if url := os.Getenv("TEST_DATABASE_URL"); url != "" {
		return url
	}
	if os.Getenv("REQUIRE_TEST_DB") == "1" {
		t.Fatal("TEST_DATABASE_URL not set but REQUIRE_TEST_DB=1")
	}
	t.Skip("TEST_DATABASE_URL not set")
	return ""
}
