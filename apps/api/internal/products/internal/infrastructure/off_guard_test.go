package infrastructure_test

import (
	"context"
	"errors"
	"fmt"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
	"example.com/lean-tracker/apps/api/internal/products/internal/infrastructure"
)

// manualClock is a clock the test moves.
type manualClock struct{ now time.Time }

func (c *manualClock) Now() time.Time { return c.now }

func (c *manualClock) advance(d time.Duration) { c.now = c.now.Add(d) }

// fakeCatalog is an OFFCatalog that counts calls and can fail.
type fakeCatalog struct {
	searches, codes int
	err             error
	product         *domain.Product
}

func (f *fakeCatalog) Search(context.Context, string) ([]domain.Product, error) {
	f.searches++
	if f.err != nil {
		return nil, f.err
	}
	return []domain.Product{{ID: "a"}}, nil
}

func (f *fakeCatalog) ByBarcode(context.Context, string) (*domain.Product, error) {
	f.codes++
	return f.product, f.err
}

const offUser = "user-a"

// sharedLimiter stands in for the Redis limiter: fixed windows and expiring values that follow the test's
// clock. Two guards given the same one behave like two instances of the API.
type sharedLimiter struct {
	clk     *manualClock
	counts  map[string]int
	expires map[string]time.Time
	limits  map[string]int
	windows map[time.Duration]bool
	asked   []string
	err     error
}

func newSharedLimiter(clk *manualClock) *sharedLimiter {
	return &sharedLimiter{clk: clk, counts: map[string]int{}, expires: map[string]time.Time{}, limits: map[string]int{}, windows: map[time.Duration]bool{}}
}

func (l *sharedLimiter) live(key string) bool { return l.clk.now.Before(l.expires[key]) }

func (l *sharedLimiter) Allow(_ context.Context, key string, limit int, window time.Duration) (bool, error) {
	l.asked = append(l.asked, key)
	l.limits[key] = limit
	l.windows[window] = true
	if l.err != nil {
		return false, l.err
	}
	if !l.live(key) {
		l.counts[key], l.expires[key] = 0, l.clk.now.Add(window)
	}
	l.counts[key]++
	return l.counts[key] <= limit, nil
}

func (l *sharedLimiter) Put(_ context.Context, key, _ string, ttl time.Duration) (bool, error) {
	if l.err != nil {
		return false, l.err
	}
	if l.live(key) {
		return false, nil
	}
	l.expires[key] = l.clk.now.Add(ttl)
	return true, nil
}

func (l *sharedLimiter) Has(_ context.Context, key string) (bool, error) {
	return l.err == nil && l.live(key), l.err
}

func newGuard() (*infrastructure.OFFGuard, *fakeCatalog, *manualClock) {
	catalog := &fakeCatalog{}
	clk := &manualClock{now: offNow}
	return infrastructure.NewOFFGuard(catalog, newSharedLimiter(clk), clk), catalog, clk
}

func newBudgetedGuard() (*infrastructure.OFFGuard, *fakeCatalog, *sharedLimiter) {
	catalog, clk := &fakeCatalog{}, &manualClock{now: offNow}
	budget := newSharedLimiter(clk)
	return infrastructure.NewOFFGuard(catalog, budget, clk), catalog, budget
}

func TestOFFGuardServesRepeatedSearchFromCache(t *testing.T) {
	// Q10: a repeated phrase, whatever its case and spacing, is one call; the entry lives one hour.
	guard, catalog, clk := newGuard()
	ctx := context.Background()
	for _, q := range []string{"skyr", "SKYR", "  skyr "} {
		if got, err := guard.Search(ctx, offUser, q); err != nil || len(got) != 1 {
			t.Fatalf("Search(%q) = %v, %v", q, got, err)
		}
	}
	if catalog.searches != 1 {
		t.Errorf("OFF asked %d times, want 1", catalog.searches)
	}
	clk.advance(59 * time.Minute)
	_, _ = guard.Search(ctx, offUser, "skyr")
	if catalog.searches != 1 {
		t.Errorf("after 59 min OFF asked %d times, want still 1", catalog.searches)
	}
	clk.advance(2 * time.Minute)
	_, _ = guard.Search(ctx, offUser, "skyr")
	if catalog.searches != 2 {
		t.Errorf("after 61 min OFF asked %d times, want 2", catalog.searches)
	}
}

func TestOFFGuardCachesBarcodeForADayIncludingMissingProducts(t *testing.T) {
	guard, catalog, clk := newGuard()
	ctx := context.Background()
	for i := 0; i < 3; i++ {
		if p, err := guard.ByBarcode(ctx, offUser, "12345678"); err != nil || p != nil {
			t.Fatalf("ByBarcode = %v, %v, want nil (an empty answer is cached too)", p, err)
		}
	}
	if catalog.codes != 1 {
		t.Errorf("OFF asked %d times, want 1", catalog.codes)
	}
	clk.advance(23 * time.Hour)
	_, _ = guard.ByBarcode(ctx, offUser, "12345678")
	clk.advance(2 * time.Hour)
	_, _ = guard.ByBarcode(ctx, offUser, "12345678")
	if catalog.codes != 2 {
		t.Errorf("OFF asked %d times, want 2 (once more after the day)", catalog.codes)
	}
}

func TestOFFGuardDropsTheLeastRecentlyUsedAnswer(t *testing.T) {
	catalog := &fakeCatalog{}
	clk := &manualClock{now: offNow}
	guard := infrastructure.NewOFFGuard(catalog, newSharedLimiter(clk), clk).WithCacheLimit(2)
	ctx := context.Background()
	_, _ = guard.ByBarcode(ctx, offUser, "11111111")
	_, _ = guard.ByBarcode(ctx, offUser, "22222222")
	_, _ = guard.ByBarcode(ctx, offUser, "11111111") // 1 is now the most recently used
	_, _ = guard.ByBarcode(ctx, offUser, "33333333") // pushes 2 out
	if catalog.codes != 3 {
		t.Fatalf("OFF asked %d times, want 3", catalog.codes)
	}
	_, _ = guard.ByBarcode(ctx, offUser, "11111111")
	if catalog.codes != 3 {
		t.Errorf("code 1 was dropped: OFF asked %d times", catalog.codes)
	}
	_, _ = guard.ByBarcode(ctx, offUser, "22222222")
	if catalog.codes != 4 {
		t.Errorf("code 2 was kept: OFF asked %d times", catalog.codes)
	}
}

func TestOFFGuardLimitsSearchesPerMinuteForAllUsersTogether(t *testing.T) {
	// SEC2: 30 real searches a minute for the whole API; cache hits are not counted; the next minute starts afresh.
	guard, catalog, clk := newGuard()
	ctx := context.Background()
	for i := 0; i < 30; i++ {
		if _, err := guard.Search(ctx, fmt.Sprintf("user-%d", i), fmt.Sprintf("query %d", i)); err != nil {
			t.Fatalf("search %d: %v", i, err)
		}
	}
	if _, err := guard.Search(ctx, "user-new", "query 0"); err != nil {
		t.Errorf("a cache hit must not be refused: %v", err)
	}
	if _, err := guard.Search(ctx, "user-31", "query 30"); !errors.Is(err, application.ErrOFFUnavailable) {
		t.Fatalf("31st search: want ErrOFFUnavailable, got %v", err)
	}
	if catalog.searches != 30 {
		t.Errorf("OFF asked %d times, want 30: a refused call must not reach it", catalog.searches)
	}
	if _, err := guard.ByBarcode(ctx, offUser, "12345678"); err != nil {
		t.Errorf("barcode lookups have their own budget: %v", err)
	}
	clk.advance(time.Minute)
	if _, err := guard.Search(ctx, offUser, "query 30"); err != nil {
		t.Errorf("after a minute the search must go: %v", err)
	}
}

func TestOFFGuardLimitsBarcodeLookupsPerMinuteForAllUsersTogether(t *testing.T) {
	guard, _, _ := newGuard()
	ctx := context.Background()
	for i := 0; i < 80; i++ {
		if _, err := guard.ByBarcode(ctx, fmt.Sprintf("user-%d", i), fmt.Sprintf("%08d", i)); err != nil {
			t.Fatalf("lookup %d: %v", i, err)
		}
	}
	if _, err := guard.ByBarcode(ctx, "user-81", "99999999"); !errors.Is(err, application.ErrOFFUnavailable) {
		t.Errorf("81st lookup: want ErrOFFUnavailable, got %v", err)
	}
}

func TestOFFGuardGivesEachUserAPartOfTheSearchBrake(t *testing.T) { // SEC2
	guard, catalog, budget := newBudgetedGuard()
	ctx := context.Background()
	for i := 0; i < 15; i++ {
		if _, err := guard.Search(ctx, "user-a", fmt.Sprintf("query %d", i)); err != nil {
			t.Fatalf("search %d of user-a: %v", i, err)
		}
	}

	_, err := guard.Search(ctx, "user-a", "one too many")

	if !errors.Is(err, application.ErrOFFUnavailable) {
		t.Fatalf("16th search of user-a: want ErrOFFUnavailable, got %v", err)
	}
	if catalog.searches != 15 {
		t.Errorf("OFF asked %d times, want 15: a refused call must not reach it", catalog.searches)
	}
	if _, err := guard.Search(ctx, "user-b", "query of b"); err != nil {
		t.Errorf("another user must still be served: %v", err)
	}
	if budget.limits["off-search:user-a"] != 15 || !budget.windows[time.Minute] || len(budget.windows) != 1 {
		t.Errorf("budget asked with limits %v windows %v; want 15 a minute under off-search:<user>", budget.limits, budget.windows)
	}
}

func TestOFFGuardGivesEachUserAPartOfTheBarcodeBrake(t *testing.T) { // SEC2
	guard, catalog, budget := newBudgetedGuard()
	ctx := context.Background()
	for i := 0; i < 30; i++ {
		if _, err := guard.ByBarcode(ctx, "user-a", fmt.Sprintf("%08d", i)); err != nil {
			t.Fatalf("lookup %d of user-a: %v", i, err)
		}
	}

	_, err := guard.ByBarcode(ctx, "user-a", "99999999")

	if !errors.Is(err, application.ErrOFFUnavailable) || catalog.codes != 30 {
		t.Fatalf("31st lookup of user-a: err = %v, OFF asked %d times; want ErrOFFUnavailable and 30", err, catalog.codes)
	}
	if _, err := guard.ByBarcode(ctx, "user-b", "88888888"); err != nil {
		t.Errorf("another user must still be served: %v", err)
	}
	if budget.limits["off-code:user-a"] != 30 {
		t.Errorf("budget asked with limits %v; want 30 a minute under off-code:<user>", budget.limits)
	}
}

func TestOFFGuardChargesNoBudgetForACachedAnswer(t *testing.T) { // SEC2
	guard, _, budget := newBudgetedGuard()
	ctx := context.Background()
	for i := 0; i < 40; i++ {
		if _, err := guard.Search(ctx, "user-a", "skyr"); err != nil {
			t.Fatalf("search %d: %v", i, err)
		}
	}

	if len(budget.asked) != 2 { // the user's budget and the global brake
		t.Fatalf("limiter asked %d times for one real call and 39 cache hits; want 2", len(budget.asked))
	}
}

func TestOFFGuardAnswersUnavailableWhenTheBudgetCannotBeCounted(t *testing.T) { // SEC2: fail closed for OFF only
	guard, catalog, budget := newBudgetedGuard()
	budget.err = errors.New("redis down")
	ctx := context.Background()

	_, searchErr := guard.Search(ctx, "user-a", "skyr")
	_, codeErr := guard.ByBarcode(ctx, "user-a", "12345678")

	if !errors.Is(searchErr, application.ErrOFFUnavailable) || !errors.Is(codeErr, application.ErrOFFUnavailable) {
		t.Fatalf("errors = %v, %v; want ErrOFFUnavailable for both", searchErr, codeErr)
	}
	if catalog.searches+catalog.codes != 0 {
		t.Error("Open Food Facts was asked although the budget could not be counted")
	}
}

func TestOFFGuardPausesFiveMinutesAfter429(t *testing.T) {
	// Q12: after HTTP 429 nothing goes to OFF for 5 minutes, searches and barcode lookups alike; cached answers still work.
	guard, catalog, clk := newGuard()
	ctx := context.Background()
	if _, err := guard.ByBarcode(ctx, offUser, "11111111"); err != nil {
		t.Fatal(err)
	}
	catalog.err = infrastructure.ErrOFFRateLimited
	if _, err := guard.Search(ctx, offUser, "skyr"); !errors.Is(err, infrastructure.ErrOFFRateLimited) {
		t.Fatalf("want the 429 error, got %v", err)
	}
	catalog.err = nil
	calls := catalog.searches + catalog.codes
	clk.advance(4 * time.Minute)
	if _, err := guard.Search(ctx, offUser, "other"); !errors.Is(err, application.ErrOFFUnavailable) {
		t.Errorf("during the pause: want ErrOFFUnavailable, got %v", err)
	}
	if _, err := guard.ByBarcode(ctx, offUser, "22222222"); !errors.Is(err, application.ErrOFFUnavailable) {
		t.Errorf("during the pause: want ErrOFFUnavailable for a code, got %v", err)
	}
	if _, err := guard.ByBarcode(ctx, offUser, "11111111"); err != nil {
		t.Errorf("a cached answer must still be served during the pause: %v", err)
	}
	if catalog.searches+catalog.codes != calls {
		t.Error("a call reached OFF during the pause")
	}
	clk.advance(2 * time.Minute)
	if _, err := guard.Search(ctx, offUser, "other"); err != nil {
		t.Errorf("after the pause the search must go: %v", err)
	}
}

func TestOFFGuardSharesTheBrakeAndThePauseBetweenInstances(t *testing.T) { // task 17
	clk := &manualClock{now: offNow}
	limiter := newSharedLimiter(clk)
	catalogA, catalogB := &fakeCatalog{}, &fakeCatalog{}
	a, b := infrastructure.NewOFFGuard(catalogA, limiter, clk), infrastructure.NewOFFGuard(catalogB, limiter, clk)
	ctx := context.Background()
	for i := 0; i < 30; i++ {
		if _, err := a.Search(ctx, fmt.Sprintf("user-%d", i), fmt.Sprintf("query %d", i)); err != nil {
			t.Fatalf("search %d: %v", i, err)
		}
	}

	if _, err := b.Search(ctx, "user-b", "skyr"); !errors.Is(err, application.ErrOFFUnavailable) || catalogB.searches != 0 {
		t.Fatalf("31st search on another instance: err = %v, asked %d times; want ErrOFFUnavailable and 0", err, catalogB.searches)
	}

	catalogA.err = infrastructure.ErrOFFRateLimited
	_, _ = a.ByBarcode(ctx, offUser, "11111111")
	clk.advance(2 * time.Minute)
	if _, err := b.ByBarcode(ctx, offUser, "22222222"); !errors.Is(err, application.ErrOFFUnavailable) || catalogB.codes != 0 {
		t.Errorf("during the pause of another instance: err = %v, asked %d times; want ErrOFFUnavailable and 0", err, catalogB.codes)
	}
}

func TestOFFGuardDoesNotCacheErrors(t *testing.T) {
	guard, catalog, _ := newGuard()
	ctx := context.Background()
	catalog.err = errors.New("boom")
	if _, err := guard.Search(ctx, offUser, "skyr"); err == nil {
		t.Fatal("want the error")
	}
	catalog.err = nil
	if got, err := guard.Search(ctx, offUser, "skyr"); err != nil || len(got) != 1 {
		t.Errorf("after an error the next call must ask again: %v, %v", got, err)
	}
	if catalog.searches != 2 {
		t.Errorf("OFF asked %d times, want 2", catalog.searches)
	}
}
