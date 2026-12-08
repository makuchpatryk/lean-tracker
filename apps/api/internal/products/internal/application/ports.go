// Package application holds the use cases of the products module. Each use case is one user or author
// intent; it reaches the outside only through the ports below (ARCHITECTURE: ports and adapters).
package application

import (
	"context"
	"errors"
	"time"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// ErrLocked means another offsync run (sync, report or fix) holds the lock; the caller exits at once.
var ErrLocked = errors.New("products: another offsync run holds the lock")

// ErrEmptyDump means the OFF dump held no usable record, so nothing is synced or hidden.
var ErrEmptyDump = errors.New("products: the OFF dump has no usable records")

// Repository stores products for the user-facing use cases. Every method that reads for a user returns
// only products that user may see and that are not deleted (BR-001, BR-009).
type Repository interface {
	// Search returns at most limits.SearchResultLimit products whose name contains query, ordered
	// own, shared, then OFF. It returns an empty list when the search runs out of time.
	Search(ctx context.Context, userID, query string) ([]domain.Product, error)
	// ByBarcode returns the visible live products with that barcode, in no particular order.
	ByBarcode(ctx context.Context, userID, barcode string) ([]domain.Product, error)
	// Get returns the live product with that id if userID may see it, else domain.ErrNotFound.
	Get(ctx context.Context, userID, id string) (domain.Product, error)
	// Create stores a new own product; domain.ErrDuplicateBarcode when the owner has a live one with
	// the same barcode, domain.ErrIDTaken when the id is used already.
	Create(ctx context.Context, p domain.Product) error
	// Update replaces the editable data of an own product; same errors as Create plus domain.ErrNotFound.
	Update(ctx context.Context, p domain.Product) error
	// SoftDelete marks userID's own product deleted at at; domain.ErrNotFound when there is no such
	// live product of that user.
	SoftDelete(ctx context.Context, userID, id string, at time.Time) error
}

// OFFSource streams the records of an Open Food Facts dump.
type OFFSource interface {
	// Each calls fn for every record in dump order and stops at the first error from fn or the dump.
	Each(ctx context.Context, fn func(domain.OFFRecord) error) error
}

// SyncStore is what offsync needs from the database, apart from the lock.
type SyncStore interface {
	// OFFByBarcodes returns the stored OFF products (hidden ones too) with these barcodes, by barcode.
	OFFByBarcodes(ctx context.Context, barcodes []string) (map[string]domain.Product, error)
	// SaveOFF inserts or updates OFF products by id, in one transaction.
	SaveOFF(ctx context.Context, products []domain.Product) error
	// HideUnseenOFF sets DeletedAt = at on live OFF products last updated before cutoff and returns
	// how many it hid.
	HideUnseenOFF(ctx context.Context, cutoff, at time.Time) (int, error)
	// EachIncompleteOFF calls fn for every OFF product that lacks a name or kcal.
	EachIncompleteOFF(ctx context.Context, fn func(domain.Product) error) error
}

// Locker serialises offsync runs (sync, report, fix) with one database-wide lock.
type Locker interface {
	// TryLock takes the lock without waiting. acquired is false when another run holds it. The caller
	// calls unlock once when done.
	TryLock(ctx context.Context) (unlock func(), acquired bool, err error)
}
