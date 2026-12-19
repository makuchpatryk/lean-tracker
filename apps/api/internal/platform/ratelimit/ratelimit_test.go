package ratelimit

import (
	"context"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
)

// testURL returns TEST_REDIS_URL. Unset: the test is skipped, so the plain Go test run stays Redis-free;
// with REQUIRE_TEST_DB=1 (CI, the database test target) an unset URL fails instead, like testdb.URL.
func testURL(t *testing.T) string {
	t.Helper()
	if url := os.Getenv("TEST_REDIS_URL"); url != "" {
		return url
	}
	if os.Getenv("REQUIRE_TEST_DB") == "1" {
		t.Fatal("TEST_REDIS_URL not set but REQUIRE_TEST_DB=1")
	}
	t.Skip("TEST_REDIS_URL not set")
	return ""
}

func openTest(t *testing.T) *Limiter {
	t.Helper()
	l, err := Open(testURL(t))
	if err != nil {
		t.Fatalf("Open: %v", err)
	}
	t.Cleanup(func() { _ = l.Close() })
	return l
}

func TestAllowCountsWithinWindow(t *testing.T) {
	l := openTest(t)
	key := "test:" + uuid.NewString()
	for i := 1; i <= 3; i++ {
		ok, err := l.Allow(context.Background(), key, 3, time.Minute)
		if err != nil || !ok {
			t.Fatalf("call %d: ok=%v err=%v, want allowed", i, ok, err)
		}
	}
	ok, err := l.Allow(context.Background(), key, 3, time.Minute)
	if err != nil || ok {
		t.Fatalf("call 4: ok=%v err=%v, want refused", ok, err)
	}
}

func TestAllowKeysAreIndependent(t *testing.T) {
	l := openTest(t)
	a, b := "test:"+uuid.NewString(), "test:"+uuid.NewString()
	if ok, _ := l.Allow(context.Background(), a, 1, time.Minute); !ok {
		t.Fatal("first call of a refused")
	}
	if ok, _ := l.Allow(context.Background(), a, 1, time.Minute); ok {
		t.Fatal("second call of a allowed")
	}
	if ok, err := l.Allow(context.Background(), b, 1, time.Minute); err != nil || !ok {
		t.Fatalf("first call of b: ok=%v err=%v, want allowed", ok, err)
	}
}

// The window resets because Redis expires the key; the test proves the expiry is set from the first call
// and is kept on the calls past the limit, so a key never counts forever.
func TestAllowSetsExpiryOnTheKey(t *testing.T) {
	l := openTest(t)
	key := "test:" + uuid.NewString()
	for i := 0; i < 3; i++ {
		if _, err := l.Allow(context.Background(), key, 1, 30*time.Second); err != nil {
			t.Fatalf("Allow: %v", err)
		}
	}
	ttl, err := l.client.PTTL(context.Background(), key).Result()
	if err != nil {
		t.Fatalf("PTTL: %v", err)
	}
	if ttl <= 0 || ttl > 30*time.Second {
		t.Fatalf("ttl = %v, want within (0, 30s]", ttl)
	}
}

func TestAllowReturnsErrorWhenRedisIsDown(t *testing.T) {
	l, err := Open("redis://127.0.0.1:1") // nothing listens on port 1
	if err != nil {
		t.Fatalf("Open: %v", err)
	}
	defer func() { _ = l.Close() }()
	ok, err := l.Allow(context.Background(), "push:user", 10, time.Minute)
	if err == nil {
		t.Fatal("err = nil, want an error")
	}
	if ok {
		t.Fatal("ok = true on error, want false")
	}
}

func TestErrorNamesNoUserID(t *testing.T) {
	l, err := Open("redis://127.0.0.1:1")
	if err != nil {
		t.Fatalf("Open: %v", err)
	}
	defer func() { _ = l.Close() }()
	_, err = l.Allow(context.Background(), "push:3f1b-secret-user-id", 10, time.Minute)
	if err == nil {
		t.Fatal("err = nil, want an error")
	}
	if strings.Contains(err.Error(), "secret-user-id") {
		t.Fatalf("error leaks the key: %q", err)
	}
}

func TestOpenRejectsAnInvalidURLWithoutEchoingIt(t *testing.T) {
	// A wrong scheme is enough to be refused; the marker stands in for what a real URL would hold.
	const marker = "leak-marker-host"
	_, err := Open("http://" + marker)
	if err == nil {
		t.Fatal("err = nil, want an error")
	}
	if strings.Contains(err.Error(), marker) {
		t.Fatalf("error leaks the URL: %q", err)
	}
}
