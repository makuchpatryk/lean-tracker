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
// The global brake, the pause and the per-user budget live in the shared limiter (Redis), so they hold for all
// instances of the API together and one user can use only their part of the brake. The cache of answers is in
// memory, one per instance. Open Food Facts documents 10 searches and 100 product reads a minute per IP: the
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

	guardSearchKey = "off-search-all"
	guardCodeKey   = "off-code-all"
	guardPauseKey  = "off-pause"
)

// offSource asks Open Food Facts; *OFFClient implements it. The guard adds the user to it (application.OFFCatalog).
type offSource interface {
	Search(ctx context.Context, query string) ([]domain.Product, error)
	ByBarcode(ctx context.Context, code string) (*domain.Product, error)
}

// OFFGuard wraps an Open Food Facts source with an in-memory cache and, in the shared limiter, a budget per user, a global brake and a pause, so
// that the traffic to Open Food Facts stays small and under its limits and one user cannot use up what the
// others need (SEC2). Only successful answers are cached, empty ones too: a product Open Food Facts does not
// have is not asked again within the TTL. A cached answer costs no budget. A call the pause, the
// budget or the brake refuses, or that cannot be counted (limiter down), returns application.ErrOFFUnavailable without
// asking. It implements application.OFFCatalog and is safe for concurrent use.
type OFFGuard struct {
	next    offSource
	limiter application.RateLimiter
	clock   clock.Clock
	limit   int

	mu      sync.Mutex
	entries map[string]*list.Element // key -> element of order; the front is the most recently used
	order   *list.List
}

// guardEntry is one cached answer.
type guardEntry struct {
	key      string
	expires  time.Time
	products []domain.Product // a search answer
	product  *domain.Product  // a barcode answer; nil when Open Food Facts has none
}

// NewOFFGuard returns the guard in front of next, counting the calls of each user and of all together in limiter.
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
	if g.paused(ctx) || !g.allowed(ctx, "off-search:"+userID, guardUserSearchesPerMinute) || !g.allowed(ctx, guardSearchKey, guardSearchesPerMinute) {
		return nil, application.ErrOFFUnavailable
	}
	products, err := g.next.Search(ctx, query)
	if err != nil {
		g.afterError(ctx, err)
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
	if g.paused(ctx) || !g.allowed(ctx, "off-code:"+userID, guardUserCodesPerMinute) || !g.allowed(ctx, guardCodeKey, guardCodesPerMinute) {
		return nil, application.ErrOFFUnavailable
	}
	product, err := g.next.ByBarcode(ctx, code)
	if err != nil {
		g.afterError(ctx, err)
		return nil, err
	}
	g.store(guardEntry{key: key, product: product}, guardCodeTTL)
	return product, nil
}

// allowed spends one call of the budget under key: a user's own, or the brake of the whole API. A limiter that
// cannot count refuses the call (the answer then comes from the database alone, off_unavailable), so a broken
// limiter never lets calls through unlimited. The cause is logged without the key, which can hold the user id.
func (g *OFFGuard) allowed(ctx context.Context, key string, perMinute int) bool {
	ok, err := g.limiter.Allow(ctx, key, perMinute, time.Minute)
	if err != nil {
		slog.WarnContext(ctx, "open food facts call not counted, refused", "error", err)
		return false
	}
	return ok
}

// paused reports whether the API sends nothing to Open Food Facts after an HTTP 429. When that cannot be
// looked up the call is refused, like a call that cannot be counted.
func (g *OFFGuard) paused(ctx context.Context) bool {
	paused, err := g.limiter.Has(ctx, guardPauseKey)
	if err != nil {
		slog.WarnContext(ctx, "open food facts pause not known, call refused", "error", err)
		return true
	}
	return paused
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

// afterError starts the pause of the whole API when Open Food Facts rate limited it. The pause is written even
// when the caller has gone away: the next request must see it.
func (g *OFFGuard) afterError(ctx context.Context, err error) {
	if !errors.Is(err, ErrOFFRateLimited) {
		return
	}
	if _, err := g.limiter.Put(context.WithoutCancel(ctx), guardPauseKey, "1", guardPause); err != nil {
		slog.WarnContext(ctx, "open food facts pause not stored", "error", err)
	}
}
