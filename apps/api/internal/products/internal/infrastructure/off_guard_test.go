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

func newGuard() (*infrastructure.OFFGuard, *fakeCatalog, *manualClock) {
	catalog := &fakeCatalog{}
	clk := &manualClock{now: offNow}
	return infrastructure.NewOFFGuard(catalog, clk), catalog, clk
}

func TestOFFGuardServesRepeatedSearchFromCache(t *testing.T) {
	// Q10: a repeated phrase, whatever its case and spacing, is one call; the entry lives one hour.
	guard, catalog, clk := newGuard()
	ctx := context.Background()
	for _, q := range []string{"skyr", "SKYR", "  skyr "} {
		if got, err := guard.Search(ctx, q); err != nil || len(got) != 1 {
			t.Fatalf("Search(%q) = %v, %v", q, got, err)
		}
	}
	if catalog.searches != 1 {
		t.Errorf("OFF asked %d times, want 1", catalog.searches)
	}
	clk.advance(59 * time.Minute)
	_, _ = guard.Search(ctx, "skyr")
	if catalog.searches != 1 {
		t.Errorf("after 59 min OFF asked %d times, want still 1", catalog.searches)
	}
	clk.advance(2 * time.Minute)
	_, _ = guard.Search(ctx, "skyr")
	if catalog.searches != 2 {
		t.Errorf("after 61 min OFF asked %d times, want 2", catalog.searches)
	}
}

func TestOFFGuardCachesBarcodeForADayIncludingMissingProducts(t *testing.T) {
	guard, catalog, clk := newGuard()
	ctx := context.Background()
	for i := 0; i < 3; i++ {
		if p, err := guard.ByBarcode(ctx, "12345678"); err != nil || p != nil {
			t.Fatalf("ByBarcode = %v, %v, want nil (an empty answer is cached too)", p, err)
		}
	}
	if catalog.codes != 1 {
		t.Errorf("OFF asked %d times, want 1", catalog.codes)
	}
	clk.advance(23 * time.Hour)
	_, _ = guard.ByBarcode(ctx, "12345678")
	clk.advance(2 * time.Hour)
	_, _ = guard.ByBarcode(ctx, "12345678")
	if catalog.codes != 2 {
		t.Errorf("OFF asked %d times, want 2 (once more after the day)", catalog.codes)
	}
}

func TestOFFGuardDropsTheLeastRecentlyUsedAnswer(t *testing.T) {
	catalog := &fakeCatalog{}
	guard := infrastructure.NewOFFGuard(catalog, &manualClock{now: offNow}).WithCacheLimit(2)
	ctx := context.Background()
	_, _ = guard.ByBarcode(ctx, "11111111")
	_, _ = guard.ByBarcode(ctx, "22222222")
	_, _ = guard.ByBarcode(ctx, "11111111") // 1 is now the most recently used
	_, _ = guard.ByBarcode(ctx, "33333333") // pushes 2 out
	if catalog.codes != 3 {
		t.Fatalf("OFF asked %d times, want 3", catalog.codes)
	}
	_, _ = guard.ByBarcode(ctx, "11111111")
	if catalog.codes != 3 {
		t.Errorf("code 1 was dropped: OFF asked %d times", catalog.codes)
	}
	_, _ = guard.ByBarcode(ctx, "22222222")
	if catalog.codes != 4 {
		t.Errorf("code 2 was kept: OFF asked %d times", catalog.codes)
	}
}

func TestOFFGuardLimitsSearchesPerMinute(t *testing.T) {
	// Q12: 8 real searches a minute; cache hits are not counted; the next minute starts afresh.
	guard, catalog, clk := newGuard()
	ctx := context.Background()
	for i := 0; i < 8; i++ {
		if _, err := guard.Search(ctx, fmt.Sprintf("query %d", i)); err != nil {
			t.Fatalf("search %d: %v", i, err)
		}
	}
	if _, err := guard.Search(ctx, "query 0"); err != nil {
		t.Errorf("a cache hit must not be refused: %v", err)
	}
	if _, err := guard.Search(ctx, "query 8"); !errors.Is(err, application.ErrOFFUnavailable) {
		t.Fatalf("9th search: want ErrOFFUnavailable, got %v", err)
	}
	if catalog.searches != 8 {
		t.Errorf("OFF asked %d times, want 8: a refused call must not reach it", catalog.searches)
	}
	if _, err := guard.ByBarcode(ctx, "12345678"); err != nil {
		t.Errorf("barcode lookups have their own budget: %v", err)
	}
	clk.advance(time.Minute)
	if _, err := guard.Search(ctx, "query 8"); err != nil {
		t.Errorf("after a minute the search must go: %v", err)
	}
}

func TestOFFGuardLimitsBarcodeLookupsPerMinute(t *testing.T) {
	guard, _, _ := newGuard()
	ctx := context.Background()
	for i := 0; i < 80; i++ {
		if _, err := guard.ByBarcode(ctx, fmt.Sprintf("%08d", i)); err != nil {
			t.Fatalf("lookup %d: %v", i, err)
		}
	}
	if _, err := guard.ByBarcode(ctx, "99999999"); !errors.Is(err, application.ErrOFFUnavailable) {
		t.Errorf("81st lookup: want ErrOFFUnavailable, got %v", err)
	}
}

func TestOFFGuardPausesFiveMinutesAfter429(t *testing.T) {
	// Q12: after HTTP 429 nothing goes to OFF for 5 minutes, searches and barcode lookups alike; cached answers still work.
	guard, catalog, clk := newGuard()
	ctx := context.Background()
	if _, err := guard.ByBarcode(ctx, "11111111"); err != nil {
		t.Fatal(err)
	}
	catalog.err = infrastructure.ErrOFFRateLimited
	if _, err := guard.Search(ctx, "skyr"); !errors.Is(err, infrastructure.ErrOFFRateLimited) {
		t.Fatalf("want the 429 error, got %v", err)
	}
	catalog.err = nil
	calls := catalog.searches + catalog.codes
	clk.advance(4 * time.Minute)
	if _, err := guard.Search(ctx, "other"); !errors.Is(err, application.ErrOFFUnavailable) {
		t.Errorf("during the pause: want ErrOFFUnavailable, got %v", err)
	}
	if _, err := guard.ByBarcode(ctx, "22222222"); !errors.Is(err, application.ErrOFFUnavailable) {
		t.Errorf("during the pause: want ErrOFFUnavailable for a code, got %v", err)
	}
	if _, err := guard.ByBarcode(ctx, "11111111"); err != nil {
		t.Errorf("a cached answer must still be served during the pause: %v", err)
	}
	if catalog.searches+catalog.codes != calls {
		t.Error("a call reached OFF during the pause")
	}
	clk.advance(2 * time.Minute)
	if _, err := guard.Search(ctx, "other"); err != nil {
		t.Errorf("after the pause the search must go: %v", err)
	}
}

func TestOFFGuardDoesNotCacheErrors(t *testing.T) {
	guard, catalog, _ := newGuard()
	ctx := context.Background()
	catalog.err = errors.New("boom")
	if _, err := guard.Search(ctx, "skyr"); err == nil {
		t.Fatal("want the error")
	}
	catalog.err = nil
	if got, err := guard.Search(ctx, "skyr"); err != nil || len(got) != 1 {
		t.Errorf("after an error the next call must ask again: %v, %v", got, err)
	}
	if catalog.searches != 2 {
		t.Errorf("OFF asked %d times, want 2", catalog.searches)
	}
}
