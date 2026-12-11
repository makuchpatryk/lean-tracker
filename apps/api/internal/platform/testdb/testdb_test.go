package testdb_test

import (
	"runtime"
	"testing"

	"example.com/lean-tracker/apps/api/internal/platform/testdb"
)

// recorder is a testing.TB whose Fatal and Skip record the call and stop the goroutine, as the real
// ones do, so the test can see which one URL chose.
type recorder struct {
	testing.TB
	fatal   string
	skipped string
}

func (r *recorder) Helper() {}

func (r *recorder) Fatal(args ...any) {
	r.fatal = args[0].(string)
	runtime.Goexit()
}

func (r *recorder) Skip(args ...any) {
	r.skipped = args[0].(string)
	runtime.Goexit()
}

// urlOf runs testdb.URL on its own goroutine, because Fatal and Skip end the goroutine they run on.
func urlOf(r *recorder) string {
	var url string
	done := make(chan struct{})
	go func() {
		defer close(done)
		url = testdb.URL(r)
	}()
	<-done
	return url
}

func TestURLReturnsTheConfiguredDatabase(t *testing.T) {
	t.Setenv("TEST_DATABASE_URL", "postgres://example")
	t.Setenv("REQUIRE_TEST_DB", "1")
	r := &recorder{TB: t}

	if got := urlOf(r); got != "postgres://example" {
		t.Fatalf("URL = %q, want the configured one", got)
	}
	if r.fatal != "" || r.skipped != "" {
		t.Fatalf("fatal %q, skipped %q: want neither", r.fatal, r.skipped)
	}
}

func TestURLSkipsWhenUnsetAndNotRequired(t *testing.T) {
	t.Setenv("TEST_DATABASE_URL", "")
	t.Setenv("REQUIRE_TEST_DB", "")
	r := &recorder{TB: t}

	urlOf(r)

	if r.skipped != "TEST_DATABASE_URL not set" || r.fatal != "" {
		t.Fatalf("skipped %q, fatal %q: want a skip only", r.skipped, r.fatal)
	}
}

func TestURLFailsWhenUnsetAndRequired(t *testing.T) {
	t.Setenv("TEST_DATABASE_URL", "")
	t.Setenv("REQUIRE_TEST_DB", "1")
	r := &recorder{TB: t}

	urlOf(r)

	if r.fatal != "TEST_DATABASE_URL not set but REQUIRE_TEST_DB=1" || r.skipped != "" {
		t.Fatalf("fatal %q, skipped %q: want a failure only", r.fatal, r.skipped)
	}
}
