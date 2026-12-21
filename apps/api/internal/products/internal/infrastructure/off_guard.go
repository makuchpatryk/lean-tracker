package infrastructure

import (
	"container/list"
	"context"
	"errors"
	"log/slog"
	"strings"
	"sync"
	"time"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// Limits towards Open Food Facts (Q10, Q12, Q17; SEC2). They are constants of the adapter, not configuration.
// The global brake counts in memory, and the API runs on one Cloud Run instance, so it holds for the whole API
// (deploy-api.yml: --max-instances 1). The per-user budget counts in the shared limiter, so one user can use
// only their part of it. Open Food Facts documents 10 searches and 100 product reads a minute per IP: the
// search brake of 30 is above that and has to be agreed with them before the first public use (deploy.md).
const (
	guardSearchesPerMinute = 30
	guardCodesPerMinute    = 80
	// A user's own part of the brake, per minute: a search typed with a 300 ms debounce stays well inside it.
	guardUserSearchesPerMinute = 15
	guardUserCodesPerMinute    = 30
	// guardPause is how long the guard sends nothing after Open Food Facts answered HTTP 429.
	guardPause      = 5 * time.Minute
	guardSearchTTL  = time.Hour
	guardCodeTTL    = 24 * time.Hour
	guardCacheLimit = 2000
)

// offSource asks Open Food Facts; *OFFClient implements it. The guard adds the user to it (application.OFFCatalog).
type offSource interface {
	Search(ctx context.Context, query string) ([]domain.Product, error)
	ByBarcode(ctx context.Context, code string) (*domain.Product, error)
}

// OFFGuard wraps an Open Food Facts source with an in-memory cache, a budget per user and a global brake, so
// that the traffic to Open Food Facts stays small and under its limits and one user cannot use up what the
// others need (SEC2). Only successful answers are cached, empty ones too: a product Open Food Facts does not
// have is not asked again within the TTL. A cached answer costs no budget. A call the budget or the brake
// refuses, or whose budget cannot be counted (limiter down), returns application.ErrOFFUnavailable without
// asking. It implements application.OFFCatalog and is safe for concurrent use.
type OFFGuard struct {
	next    offSource
	limiter application.RateLimiter
	clock   clock.Clock
	limit   int

	mu          sync.Mutex
	entries     map[string]*list.Element // key -> element of order; the front is the most recently used
	order       *list.List
	windowStart time.Time
	searches    int
	codes       int
	pausedUntil time.Time
}

// guardEntry is one cached answer.
type guardEntry struct {
	key      string
	expires  time.Time
	products []domain.Product // a search answer
	product  *domain.Product  // a barcode answer; nil when Open Food Facts has none
}

// NewOFFGuard returns the guard in front of next, counting the budget of each user in limiter.
func NewOFFGuard(next offSource, limiter application.RateLimiter, clk clock.Clock) *OFFGuard {
	return &OFFGuard{
		next: next, limiter: limiter, clock: clk, limit: guardCacheLimit,
		entries: map[string]*list.Element{}, order: list.New(),
	}
}

// WithCacheLimit returns the guard keeping at most n answers; tests use a small one.
func (g *OFFGuard) WithCacheLimit(n int) *OFFGuard {
	g.limit = n
	return g
}

// Search implements application.OFFCatalog. Queries that differ only in case and spacing share an entry.
func (g *OFFGuard) Search(ctx context.Context, userID, query string) ([]domain.Product, error) {
	key := "q:" + strings.ToLower(strings.Join(strings.Fields(query), " "))
	if e, ok := g.cached(key); ok {
		return e.products, nil
	}
	if !g.userAllowed(ctx, "off-search:"+userID, guardUserSearchesPerMinute) || !g.allow(&g.searches, guardSearchesPerMinute) {
		return nil, application.ErrOFFUnavailable
	}
	products, err := g.next.Search(ctx, query)
	if err != nil {
		g.afterError(err)
		return nil, err
	}
	g.store(guardEntry{key: key, products: products}, guardSearchTTL)
	return products, nil
}

// ByBarcode implements application.OFFCatalog.
func (g *OFFGuard) ByBarcode(ctx context.Context, userID, code string) (*domain.Product, error) {
	key := "c:" + code
	if e, ok := g.cached(key); ok {
		return e.product, nil
	}
	if !g.userAllowed(ctx, "off-code:"+userID, guardUserCodesPerMinute) || !g.allow(&g.codes, guardCodesPerMinute) {
		return nil, application.ErrOFFUnavailable
	}
	product, err := g.next.ByBarcode(ctx, code)
	if err != nil {
		g.afterError(err)
		return nil, err
	}
	g.store(guardEntry{key: key, product: product}, guardCodeTTL)
	return product, nil
}

// userAllowed spends one call of the user's budget. A limiter that cannot count refuses the call (the answer
// then comes from the database alone, off_unavailable), so a broken limiter never lets one user through
// unlimited. The cause is logged without the key, which holds the user id.
func (g *OFFGuard) userAllowed(ctx context.Context, key string, perMinute int) bool {
	ok, err := g.limiter.Allow(ctx, key, perMinute, time.Minute)
	if err != nil {
		slog.WarnContext(ctx, "open food facts budget not counted, call refused", "error", err)
		return false
	}
	return ok
}

// cached returns the live entry for key and marks it most recently used; an expired one is dropped.
func (g *OFFGuard) cached(key string) (guardEntry, bool) {
	g.mu.Lock()
	defer g.mu.Unlock()
	el, ok := g.entries[key]
	if !ok {
		return guardEntry{}, false
	}
	e := el.Value.(guardEntry)
	if !g.clock.Now().Before(e.expires) {
		g.order.Remove(el)
		delete(g.entries, key)
		return guardEntry{}, false
	}
	g.order.MoveToFront(el)
	return e, true
}

func (g *OFFGuard) store(e guardEntry, ttl time.Duration) {
	g.mu.Lock()
	defer g.mu.Unlock()
	e.expires = g.clock.Now().Add(ttl)
	if el, ok := g.entries[e.key]; ok {
		el.Value = e
		g.order.MoveToFront(el)
		return
	}
	g.entries[e.key] = g.order.PushFront(e)
	for g.order.Len() > g.limit {
		oldest := g.order.Back()
		g.order.Remove(oldest)
		delete(g.entries, oldest.Value.(guardEntry).key)
	}
}

// allow counts one real call in counter and says whether it may go: not during a pause and not past perMinute in
// the current minute. Cache hits never come here, so they cost nothing.
func (g *OFFGuard) allow(counter *int, perMinute int) bool {
	g.mu.Lock()
	defer g.mu.Unlock()
	now := g.clock.Now()
	if now.Before(g.pausedUntil) {
		return false
	}
	if now.Sub(g.windowStart) >= time.Minute {
		g.windowStart, g.searches, g.codes = now, 0, 0
	}
	if *counter >= perMinute {
		return false
	}
	*counter++
	return true
}

// afterError starts the pause when Open Food Facts rate limited the API.
func (g *OFFGuard) afterError(err error) {
	if !errors.Is(err, ErrOFFRateLimited) {
		return
	}
	g.mu.Lock()
	defer g.mu.Unlock()
	g.pausedUntil = g.clock.Now().Add(guardPause)
}
