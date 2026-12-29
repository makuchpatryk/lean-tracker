// Package products is the public entry of the products module: name search and barcode lookup
// (GET /v1/products/search, GET /v1/products/barcode/{code}; FR-005, FR-006), which read own and shared
// products from the database and ask Open Food Facts live, and the sync stores of own products, favorites
// and recents (FR-008, FR-009, FR-010, FR-013). The API stores no Open Food Facts product (AD13). Own
// products reach the server only through sync.
package products

import (
	"net/http"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/products/internal/transport"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// ProductHandler implements the product routes of the generated strict server. It is not called Handler
// because cmd/api embeds every module's handler in one struct, and two embedded fields cannot share a name.
type ProductHandler = transport.Handler

// DB is what the module needs from the database; *pgxpool.Pool satisfies it.
type DB = infrastructure.DB

// RateLimiter counts the Open Food Facts calls of each user and of the whole API; cmd/api fills it with a
// shared counter (Redis).
type RateLimiter = application.RateLimiter

// New builds the module from a database handle, an HTTP client for Open Food Facts, a clock, the limiter of
// the calls to Open Food Facts and the optional contact for the User-Agent. The module builds its own
// adapters (Postgres, the Open Food Facts client behind a cache and a brake) because Go's internal/ rule hides products/internal/infrastructure
// from cmd/api, which stays the composition root by creating the pool, the client and the clock and
// passing them in (ARCHITECTURE AD11).
func New(db DB, httpClient *http.Client, clk clock.Clock, limiter RateLimiter, offContact string) *ProductHandler {
	repo := infrastructure.NewRepository(db)
	off := infrastructure.NewOFFGuard(infrastructure.NewOFFClient(httpClient, clk, offContact), limiter, clk)
	return transport.NewHandler(application.NewSearch(repo, off), application.NewLookupBarcode(repo, off))
}

// NewSyncStores builds the sync stores of the module: own products, favorites and recents. They need no
// database handle: sync passes the Querier of its own transaction to every call, which is what makes
// the writes of one push atomic (ARCHITECTURE AD11).
func NewSyncStores() []sync.Store {
	return []sync.Store{
		infrastructure.NewOwnProductsStore(),
		infrastructure.NewFavoritesStore(),
		infrastructure.NewRecentsStore(),
	}
}
