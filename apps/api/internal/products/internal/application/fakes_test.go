package application_test

import (
	"context"
	"sort"
	"strings"
	"time"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

type fixedClock struct{ now time.Time }

func (c fixedClock) Now() time.Time { return c.now }

func ptr(v float64) *float64 { return &v }

// fakeStore is an in-memory Repository and SyncStore that behaves like the real one: it filters by
// visibility and deletion, and it stores OFF products by id.
type fakeStore struct {
	products map[string]domain.Product
	saves    [][]domain.Product // every SaveOFF call, to see batching
}

func newFakeStore(ps ...domain.Product) *fakeStore {
	s := &fakeStore{products: map[string]domain.Product{}}
	for _, p := range ps {
		s.products[p.ID] = p
	}
	return s
}

func (s *fakeStore) visibleTo(userID string) []domain.Product {
	var out []domain.Product
	for _, p := range s.products {
		if p.DeletedAt == nil && domain.Visible(p, userID) {
			out = append(out, p)
		}
	}
	sort.Slice(out, func(i, j int) bool { return out[i].ID < out[j].ID })
	return out
}

func (s *fakeStore) Search(_ context.Context, userID, query string) ([]domain.Product, error) {
	var out []domain.Product
	for _, p := range s.visibleTo(userID) {
		if strings.Contains(strings.ToLower(p.Fields.Name), strings.ToLower(query)) {
			out = append(out, p)
		}
	}
	return out, nil
}

func (s *fakeStore) ByBarcode(_ context.Context, userID, barcode string) ([]domain.Product, error) {
	var out []domain.Product
	for _, p := range s.visibleTo(userID) {
		if p.Fields.Barcode == barcode {
			out = append(out, p)
		}
	}
	return out, nil
}

func (s *fakeStore) Get(_ context.Context, userID, id string) (domain.Product, error) {
	for _, p := range s.visibleTo(userID) {
		if p.ID == id {
			return p, nil
		}
	}
	return domain.Product{}, domain.ErrNotFound
}

func (s *fakeStore) barcodeTaken(p domain.Product) bool {
	if p.Fields.Barcode == "" {
		return false
	}
	for _, o := range s.products {
		if o.ID != p.ID && o.Source == domain.SourceOwn && o.OwnerID == p.OwnerID && o.DeletedAt == nil && o.Fields.Barcode == p.Fields.Barcode {
			return true
		}
	}
	return false
}

func (s *fakeStore) Create(_ context.Context, p domain.Product) error {
	if _, taken := s.products[p.ID]; taken {
		return domain.ErrIDTaken
	}
	if s.barcodeTaken(p) {
		return domain.ErrDuplicateBarcode
	}
	s.products[p.ID] = p
	return nil
}

func (s *fakeStore) Update(_ context.Context, p domain.Product) error {
	if _, ok := s.products[p.ID]; !ok {
		return domain.ErrNotFound
	}
	if s.barcodeTaken(p) {
		return domain.ErrDuplicateBarcode
	}
	s.products[p.ID] = p
	return nil
}

func (s *fakeStore) SoftDelete(_ context.Context, userID, id string, at time.Time) error {
	p, ok := s.products[id]
	if !ok || p.DeletedAt != nil || p.OwnerID != userID {
		return domain.ErrNotFound
	}
	p.DeletedAt = &at
	s.products[id] = p
	return nil
}

func (s *fakeStore) OFFByBarcodes(_ context.Context, barcodes []string) (map[string]domain.Product, error) {
	out := map[string]domain.Product{}
	for _, p := range s.products {
		for _, code := range barcodes {
			if p.Source == domain.SourceOff && p.Fields.Barcode == code {
				out[code] = p
			}
		}
	}
	return out, nil
}

func (s *fakeStore) SaveOFF(_ context.Context, ps []domain.Product) error {
	s.saves = append(s.saves, ps)
	for _, p := range ps {
		s.products[p.ID] = p
	}
	return nil
}

func (s *fakeStore) HideUnseenOFF(_ context.Context, cutoff, at time.Time) (int, error) {
	n := 0
	for id, p := range s.products {
		if p.Source == domain.SourceOff && p.DeletedAt == nil && p.UpdatedAt.Before(cutoff) {
			p.DeletedAt = &at
			s.products[id] = p
			n++
		}
	}
	return n, nil
}

func (s *fakeStore) EachIncompleteOFF(_ context.Context, fn func(domain.Product) error) error {
	var barcodes []string
	for _, p := range s.products {
		if p.Source == domain.SourceOff && !p.Fields.Complete() {
			barcodes = append(barcodes, p.Fields.Barcode)
		}
	}
	sort.Strings(barcodes)
	for _, code := range barcodes {
		for _, p := range s.products {
			if p.Source == domain.SourceOff && p.Fields.Barcode == code {
				if err := fn(p); err != nil {
					return err
				}
			}
		}
	}
	return nil
}

// fakeLocker is a Locker that is free or held by someone else.
type fakeLocker struct {
	held     bool
	unlocked int
}

func (l *fakeLocker) TryLock(context.Context) (func(), bool, error) {
	if l.held {
		return nil, false, nil
	}
	return func() { l.unlocked++ }, true, nil
}

// fakeSource is a dump held in memory.
type fakeSource struct{ records []domain.OFFRecord }

func (s fakeSource) Each(ctx context.Context, fn func(domain.OFFRecord) error) error {
	for _, r := range s.records {
		if err := ctx.Err(); err != nil {
			return err
		}
		if err := fn(r); err != nil {
			return err
		}
	}
	return nil
}

func offRecord(code, name string, kcal *float64) domain.OFFRecord {
	return domain.OFFRecord{Code: code, Name: name, Kcal: kcal, Protein: ptr(1), Fat: ptr(2), Carbs: ptr(3)}
}
