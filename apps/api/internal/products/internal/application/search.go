package application

import (
	"context"
	"strings"
	"sync"
	"unicode/utf8"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// offQueryMin is the shortest query that is sent to Open Food Facts: a shorter one matches too much and
// would only spend the rate limit (Q11). Such a query is answered from own and shared products.
const offQueryMin = 3

// Search finds products by name for one user (FR-006).
type Search struct {
	repo Repository
	off  OFFCatalog
}

// NewSearch returns the use case reading own and shared products from repo and Open Food Facts from off.
func NewSearch(repo Repository, off OFFCatalog) *Search { return &Search{repo: repo, off: off} }

// Execute trims the query, rejects one outside 2-30 characters with *domain.ValidationError and returns
// the visible matches: own, shared, then live Open Food Facts, at most 30. The database and Open Food
// Facts are asked at the same time. offUnavailable is true when Open Food Facts was asked and failed; the
// own and shared products still come back. A database error is an error.
func (u *Search) Execute(ctx context.Context, userID, query string) (products []domain.Product, offUnavailable bool, err error) {
	query = strings.TrimSpace(query)
	n := utf8.RuneCountInString(query)
	if n < limits.SearchQueryMin || n > limits.SearchQueryMax {
		return nil, false, &domain.ValidationError{Field: domain.FieldQuery, Reason: "must be 2 to 30 characters"}
	}
	askOFF := n >= offQueryMin
	var (
		off    []domain.Product
		offErr error
		wg     sync.WaitGroup
	)
	if askOFF {
		wg.Add(1)
		go func() {
			defer wg.Done()
			off, offErr = u.off.Search(ctx, userID, query)
		}()
	}
	found, err := u.repo.Search(ctx, userID, query)
	wg.Wait()
	if err != nil {
		return nil, false, err
	}
	if offErr != nil {
		return capped(found), true, nil
	}
	return capped(append(found, off...)), false, nil
}

func capped(products []domain.Product) []domain.Product {
	if len(products) > limits.SearchResultLimit {
		return products[:limits.SearchResultLimit]
	}
	return products
}

// LookupBarcode finds the candidates for a scanned barcode (FR-005).
type LookupBarcode struct {
	repo Repository
	off  OFFCatalog
}

// NewLookupBarcode returns the use case reading own and shared products from repo and Open Food Facts
// from off.
func NewLookupBarcode(repo Repository, off OFFCatalog) *LookupBarcode {
	return &LookupBarcode{repo: repo, off: off}
}

// Execute rejects a code that is not 8-13 digits with *domain.ValidationError and returns the visible
// products with that barcode: the caller's own first, then shared, then Open Food Facts, asked live at
// the same time as the database. The list is empty when the barcode is unknown. offUnavailable is true
// when Open Food Facts failed; the own and shared candidates still come back.
func (u *LookupBarcode) Execute(ctx context.Context, userID, code string) (products []domain.Product, offUnavailable bool, err error) {
	if !domain.IsBarcode(code) {
		return nil, false, &domain.ValidationError{Field: domain.FieldBarcode, Reason: "must be 8 to 13 digits"}
	}
	var (
		off    *domain.Product
		offErr error
		wg     sync.WaitGroup
	)
	wg.Add(1)
	go func() {
		defer wg.Done()
		off, offErr = u.off.ByBarcode(ctx, userID, code)
	}()
	found, err := u.repo.ByBarcode(ctx, userID, code)
	wg.Wait()
	if err != nil {
		return nil, false, err
	}
	if offErr != nil {
		return domain.OrderCandidates(found, userID), true, nil
	}
	if off != nil {
		found = append(found, *off)
	}
	return domain.OrderCandidates(found, userID), false, nil
}
