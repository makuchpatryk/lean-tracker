package application

import (
	"context"
	"strings"
	"unicode/utf8"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// Search finds products by name for one user (FR-006).
type Search struct{ repo Repository }

// NewSearch returns the use case reading from repo.
func NewSearch(repo Repository) *Search { return &Search{repo: repo} }

// Execute trims the query, rejects one outside 2-30 characters with *domain.ValidationError and returns
// the visible matches in repository order: own, shared, OFF, at most 30.
func (u *Search) Execute(ctx context.Context, userID, query string) ([]domain.Product, error) {
	query = strings.TrimSpace(query)
	if n := utf8.RuneCountInString(query); n < limits.SearchQueryMin || n > limits.SearchQueryMax {
		return nil, &domain.ValidationError{Field: domain.FieldQuery, Reason: "must be 2 to 30 characters"}
	}
	return u.repo.Search(ctx, userID, query)
}

// LookupBarcode finds the candidates for a scanned barcode (FR-005).
type LookupBarcode struct{ repo Repository }

// NewLookupBarcode returns the use case reading from repo.
func NewLookupBarcode(repo Repository) *LookupBarcode { return &LookupBarcode{repo: repo} }

// Execute rejects a code that is not 8-13 digits with *domain.ValidationError and returns the visible
// products with that barcode: the caller's own first, then shared, then OFF. The list is empty when the
// barcode is unknown.
func (u *LookupBarcode) Execute(ctx context.Context, userID, code string) ([]domain.Product, error) {
	if !domain.IsBarcode(code) {
		return nil, &domain.ValidationError{Field: domain.FieldBarcode, Reason: "must be 8 to 13 digits"}
	}
	found, err := u.repo.ByBarcode(ctx, userID, code)
	if err != nil {
		return nil, err
	}
	return domain.OrderCandidates(found, userID), nil
}
