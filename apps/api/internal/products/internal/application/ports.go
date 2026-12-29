// Package application holds the use cases of the products module. Each use case is one user intent; it
// reaches the outside only through the ports below (ARCHITECTURE: ports and adapters).
package application

import (
	"context"
	"errors"
	"time"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// ErrOFFUnavailable means Open Food Facts was not asked or did not answer: the API's own rate limit or the
// user's budget refused the call, a limit could not be counted, or Open Food Facts failed, timed out or rate
// limited the API (AD13). The use cases turn it, like any other OFF error, into the off_unavailable flag; it is never an API error.
var ErrOFFUnavailable = errors.New("products: Open Food Facts is unavailable")

// Repository reads the own and shared products of the database for the user-facing use cases. Every
// method returns only products that user may see and that are not deleted (BR-001, BR-009). Open Food
// Facts products are not stored (AD13).
type Repository interface {
	// Search returns at most limits.SearchResultLimit products whose name contains query, ordered own,
	// then shared. It returns an empty list when the search runs out of time.
	Search(ctx context.Context, userID, query string) ([]domain.Product, error)
	// ByBarcode returns the visible live products with that barcode, in no particular order.
	ByBarcode(ctx context.Context, userID, barcode string) ([]domain.Product, error)
}

// OFFCatalog asks Open Food Facts live on behalf of one user. It returns only complete products (a name and
// kcal, FR-007), the ones sold in Poland first in a search (Q18). The user is there so that one user cannot
// use up the budget of the others (SEC2); the answer does not depend on them.
type OFFCatalog interface {
	// Search returns the products whose name matches query, at most limits.SearchResultLimit.
	Search(ctx context.Context, userID, query string) ([]domain.Product, error)
	// ByBarcode returns the product with that barcode, or nil when Open Food Facts has none (or an
	// incomplete one).
	ByBarcode(ctx context.Context, userID, code string) (*domain.Product, error)
}

// RateLimiter counts calls per key and says whether a call is within limit calls per window. It also keeps the
// pause towards Open Food Facts. It is shared by all instances of the API (Redis), so the limits hold for all
// of them together. An error means it could not count or look up.
type RateLimiter interface {
	Allow(ctx context.Context, key string, limit int, window time.Duration) (bool, error)
	// Put keeps value under key for ttl; false when the key already holds one.
	Put(ctx context.Context, key, value string, ttl time.Duration) (bool, error)
	// Has reports whether key holds a value that has not expired.
	Has(ctx context.Context, key string) (bool, error)
}
