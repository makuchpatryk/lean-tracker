// Package products is the public entry of the products module: name search, barcode lookup and own
// products (GET /v1/products/search, GET /v1/products/barcode/{code}, POST, PUT and DELETE
// /v1/products; FR-005, FR-006, FR-008), and the Open Food Facts import tools (offsync).
package products

import (
	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/products/internal/transport"
)

// ProductHandler implements the product routes of the generated strict server. It is not called Handler
// because cmd/api embeds every module's handler in one struct, and two embedded fields cannot share a name.
type ProductHandler = transport.Handler

// DB is what the module needs from the database; *pgxpool.Pool satisfies it.
type DB = infrastructure.DB

// New builds the module from a database handle and a clock. The module builds its own Postgres adapter
// because Go's internal/ rule hides products/internal/infrastructure from cmd/api, which stays the
// composition root by creating the pool and the clock and passing them in (ARCHITECTURE AD11).
func New(db DB, clk clock.Clock) *ProductHandler {
	repo := infrastructure.NewRepository(db)
	return transport.NewHandler(
		application.NewSearch(repo),
		application.NewLookupBarcode(repo),
		application.NewCreateOwn(repo, clk),
		application.NewUpdateOwn(repo, clk),
		application.NewDeleteOwn(repo, clk),
	)
}
