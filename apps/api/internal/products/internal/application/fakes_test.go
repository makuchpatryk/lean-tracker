package application_test

import (
	"context"
	"sort"
	"strings"
	"sync"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

func ptr(v float64) *float64 { return &v }

// fakeStore is an in-memory Repository that behaves like the real one: it filters by visibility and
// deletion and holds no OFF products.
type fakeStore struct {
	products map[string]domain.Product
	err      error
}

func newFakeStore(ps ...domain.Product) *fakeStore {
	s := &fakeStore{products: map[string]domain.Product{}}
	for _, p := range ps {
		s.products[p.ID] = p
	}
	return s
}

// canSee is the visibility rule of BR-001 and BR-009 for the fakes: an OFF product, the user's own products
// and other users' shared ones. The real rule is the SQL of the repository, tested against Postgres.
func canSee(p domain.Product, userID string) bool {
	return p.Source == domain.SourceOff || p.OwnerID == userID || p.IsShared
}

func (s *fakeStore) visibleTo(userID string) []domain.Product {
	var out []domain.Product
	for _, p := range s.products {
		if p.DeletedAt == nil && canSee(p, userID) {
			out = append(out, p)
		}
	}
	sort.Slice(out, func(i, j int) bool { return out[i].ID < out[j].ID })
	return out
}

func (s *fakeStore) Search(_ context.Context, userID, query string) ([]domain.Product, error) {
	if s.err != nil {
		return nil, s.err
	}
	var out []domain.Product
	for _, p := range s.visibleTo(userID) {
		if strings.Contains(strings.ToLower(p.Fields.Name), strings.ToLower(query)) {
			out = append(out, p)
		}
	}
	return out, nil
}

func (s *fakeStore) ByBarcode(_ context.Context, userID, barcode string) ([]domain.Product, error) {
	if s.err != nil {
		return nil, s.err
	}
	var out []domain.Product
	for _, p := range s.visibleTo(userID) {
		if p.Fields.Barcode == barcode {
			out = append(out, p)
		}
	}
	return out, nil
}

// fakeOFF is an OFFCatalog with a fixed answer; it records what it was asked.
type fakeOFF struct {
	mu       sync.Mutex
	products []domain.Product
	err      error
	queries  []string
	codes    []string
	users    []string // who each call was made for
}

func (o *fakeOFF) Search(_ context.Context, userID, query string) ([]domain.Product, error) {
	o.mu.Lock()
	defer o.mu.Unlock()
	o.users = append(o.users, userID)
	o.queries = append(o.queries, query)
	return o.products, o.err
}

func (o *fakeOFF) ByBarcode(_ context.Context, userID, code string) (*domain.Product, error) {
	o.mu.Lock()
	defer o.mu.Unlock()
	o.users = append(o.users, userID)
	o.codes = append(o.codes, code)
	if o.err != nil {
		return nil, o.err
	}
	for _, p := range o.products {
		if p.Fields.Barcode == code {
			return &p, nil
		}
	}
	return nil, nil
}
