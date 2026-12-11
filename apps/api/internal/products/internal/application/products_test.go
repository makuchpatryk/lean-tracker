package application_test

import (
	"context"
	"errors"
	"testing"

	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

const (
	me    = "user-me"
	other = "user-other"
)

func ownProduct(id, owner, name, barcode string, shared bool) domain.Product {
	return domain.Product{
		ID: id, Source: domain.SourceOwn, OwnerID: owner, IsShared: shared,
		Fields: domain.Fields{Name: name, Barcode: barcode, BaseUnit: domain.UnitGram, Kcal: ptr(100)},
	}
}

func offProduct(id, name, barcode string) domain.Product {
	return domain.Product{
		ID: id, Source: domain.SourceOff,
		Fields: domain.Fields{Name: name, Barcode: barcode, BaseUnit: domain.UnitGram, Kcal: ptr(50)},
	}
}

func TestSearchRejectsQueryOutsideLimits(t *testing.T) {
	// FR-006: at least 2 characters; the API caps the query at 30.
	search := application.NewSearch(newFakeStore())
	for _, q := range []string{"", "a", " a ", "  ", "0123456789012345678901234567890"} {
		_, err := search.Execute(context.Background(), me, q)
		var invalid *domain.ValidationError
		if !errors.As(err, &invalid) || invalid.Field != domain.FieldQuery {
			t.Errorf("query %q: want *ValidationError on q, got %v", q, err)
		}
	}
}

func TestSearchTrimsQueryAndHidesOthersPrivateProducts(t *testing.T) {
	// FR-006: a private product of another user is not returned.
	store := newFakeStore(
		ownProduct("a", me, "Skyr mine", "", false),
		ownProduct("b", other, "Skyr private", "", false),
		ownProduct("c", other, "Skyr shared", "", true),
		offProduct("d", "Skyr off", "11111111"),
	)
	got, err := application.NewSearch(store).Execute(context.Background(), me, "  sky ")
	if err != nil {
		t.Fatal(err)
	}
	ids := map[string]bool{}
	for _, p := range got {
		ids[p.ID] = true
	}
	if !ids["a"] || !ids["c"] || !ids["d"] || ids["b"] || len(ids) != 3 {
		t.Errorf("results = %v, want a, c, d without b", ids)
	}
}

func TestLookupBarcodeOrdersOwnSharedOff(t *testing.T) {
	// Q16: own first, then both shared products, then OFF.
	store := newFakeStore(
		offProduct("off", "Skyr", "12345678"),
		ownProduct("shared-1", "u1", "Skyr 1", "12345678", true),
		ownProduct("shared-2", "u2", "Skyr 2", "12345678", true),
		ownProduct("mine", me, "Skyr mine", "12345678", false),
		ownProduct("private", other, "Hidden", "12345678", false),
	)
	got, err := application.NewLookupBarcode(store).Execute(context.Background(), me, "12345678")
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"mine", "shared-1", "shared-2", "off"}
	if len(got) != len(want) {
		t.Fatalf("got %d candidates, want %d", len(got), len(want))
	}
	for i, id := range want {
		if got[i].ID != id {
			t.Errorf("position %d = %s, want %s", i, got[i].ID, id)
		}
	}
}

func TestLookupBarcodeUnknownIsEmptyAndBadCodeIsRejected(t *testing.T) {
	lookup := application.NewLookupBarcode(newFakeStore())
	got, err := lookup.Execute(context.Background(), me, "99999999")
	if err != nil || len(got) != 0 {
		t.Errorf("unknown barcode: got %v, %v, want an empty list", got, err)
	}
	var invalid *domain.ValidationError
	if _, err := lookup.Execute(context.Background(), me, "12ab"); !errors.As(err, &invalid) {
		t.Errorf("bad code: want *ValidationError, got %v", err)
	}
}
