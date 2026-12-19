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

// fakeBudget is a RateLimiter that counts calls per key without a window (a test fixes the time with the
// guard's clock only) and records what it was asked.
type fakeBudget struct {
	counts  map[string]int
	asked   []string
	limits  map[string]int
	windows map[time.Duration]bool
	err     error
}

func (b *fakeBudget) Allow(_ context.Context, key string, limit int, window time.Duration) (bool, error) {
	if b.counts == nil {
		b.counts, b.limits, b.windows = map[string]int{}, map[string]int{}, map[time.Duration]bool{}
	}
	b.asked = append(b.asked, key)
	b.limits[key] = limit
	b.windows[window] = true
	if b.err != nil {
		return false, b.err
	}
	b.counts[key]++
	return b.counts[key] <= limit, nil
}

// allowAll is a RateLimiter with an unlimited budget, for tests of the cache and the global brake.
type allowAll struct{}

func (allowAll) Allow(context.Context, string, int, time.Duration) (bool, error) { return true, nil }

func newGuard() (*infrastructure.OFFGuard, *fakeCatalog, *manualClock) {
	catalog := &fakeCatalog{}
	clk := &manualClock{now: offNow}
	return infrastructure.NewOFFGuard(catalog, allowAll{}, clk), catalog, clk
}

func newBudgetedGuard() (*infrastructure.OFFGuard, *fakeCatalog, *fakeBudget) {
	catalog, budget := &fakeCatalog{}, &fakeBudget{}
	return infrastructure.NewOFFGuard(catalog, budget, &manualClock{now: offNow}), catalog, budget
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
	guard := infrastructure.NewOFFGuard(catalog, allowAll{}, &manualClock{now: offNow}).WithCacheLimit(2)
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

	if len(budget.asked) != 1 {
		t.Fatalf("budget asked %d times for one real call and 39 cache hits; want 1", len(budget.asked))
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
