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

func TestTakeReturnsAStoredValueOnce(t *testing.T) {
	l := openTest(t)
	key := "test:" + uuid.NewString()
	if stored, err := l.Put(context.Background(), key, "value", time.Minute); err != nil || !stored {
		t.Fatalf("Put() = %v, %v, want stored", stored, err)
	}

	value, found, err := l.Take(context.Background(), key)
	if err != nil || !found || value != "value" {
		t.Fatalf("first Take() = %q, %v, %v, want the value", value, found, err)
	}
	if value, found, err := l.Take(context.Background(), key); err != nil || found || value != "" {
		t.Fatalf("second Take() = %q, %v, %v, want nothing", value, found, err)
	}
}

func TestPutKeepsTheFirstValueAndExpires(t *testing.T) {
	l := openTest(t)
	key := "test:" + uuid.NewString()
	if _, err := l.Put(context.Background(), key, "first", 30*time.Second); err != nil {
		t.Fatal(err)
	}

	stored, err := l.Put(context.Background(), key, "second", time.Hour)

	if err != nil || stored {
		t.Fatalf("second Put() = %v, %v, want not stored", stored, err)
	}
	ttl, err := l.client.PTTL(context.Background(), key).Result()
	if err != nil || ttl <= 0 || ttl > 30*time.Second {
		t.Fatalf("ttl = %v, %v, want within (0, 30s]", ttl, err)
	}
	if value, _, _ := l.Take(context.Background(), key); value != "first" {
		t.Fatalf("value = %q, want first", value)
	}
}

func TestHasFollowsTheKey(t *testing.T) {
	l := openTest(t)
	key := "test:" + uuid.NewString()
	if has, err := l.Has(context.Background(), key); err != nil || has {
		t.Fatalf("Has() before Put = %v, %v, want false", has, err)
	}
	if _, err := l.Put(context.Background(), key, "1", time.Minute); err != nil {
		t.Fatal(err)
	}
	if has, err := l.Has(context.Background(), key); err != nil || !has {
		t.Fatalf("Has() after Put = %v, %v, want true", has, err)
	}
}

func TestStoreErrorsNameNoSecretOfTheKey(t *testing.T) {
	l, err := Open("redis://127.0.0.1:1") // nothing listens on port 1
	if err != nil {
		t.Fatalf("Open: %v", err)
	}
	defer func() { _ = l.Close() }()
	const key = "pkce:secret-state"
	_, putErr := l.Put(context.Background(), key, "secret-value", time.Minute)
	_, _, takeErr := l.Take(context.Background(), key)
	_, hasErr := l.Has(context.Background(), key)
	for name, err := range map[string]error{"Put": putErr, "Take": takeErr, "Has": hasErr} {
		if err == nil {
			t.Errorf("%s: err = nil, want an error", name)
			continue
		}
		if strings.Contains(err.Error(), "secret") {
			t.Errorf("%s: error leaks the key or the value: %q", name, err)
		}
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
