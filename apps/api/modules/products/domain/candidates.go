package domain

import "sort"

// OrderCandidates sorts the products found for one barcode into the lookup order of FR-005: the
// caller's own product first, then other users' shared products, then Open Food Facts. The sort is
// stable, so products of the same rank keep the order the repository returned (two shared products
// with one barcode both stay in the list).
func OrderCandidates(products []Product, userID string) []Product {
	ordered := append([]Product(nil), products...)
	sort.SliceStable(ordered, func(i, j int) bool {
		return rank(ordered[i], userID) < rank(ordered[j], userID)
	})
	return ordered
}

func rank(p Product, userID string) int {
	switch {
	case p.Source == SourceOwn && p.OwnerID == userID:
		return 0
	case p.Source == SourceOwn:
		return 1
	default:
		return 2
	}
}
