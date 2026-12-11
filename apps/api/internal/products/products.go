// Package products is the public entry of the products module: name search and barcode lookup
// (GET /v1/products/search, GET /v1/products/barcode/{code}; FR-005, FR-006), the sync stores of own
// products, favorites and recents (FR-008, FR-009, FR-010, FR-013) and the Open Food Facts import
// tools (offsync). Own products reach the server only through sync.
package products

import (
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

// New builds the module from a database handle. The module builds its own Postgres adapter because
// Go's internal/ rule hides products/internal/infrastructure from cmd/api, which stays the composition
// root by creating the pool and passing it in (ARCHITECTURE AD11).
func New(db DB) *ProductHandler {
	repo := infrastructure.NewRepository(db)
	return transport.NewHandler(application.NewSearch(repo), application.NewLookupBarcode(repo))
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
