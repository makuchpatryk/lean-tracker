package application_test

import (
	"context"
	"errors"
	"fmt"
	"testing"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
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

func ids(products []domain.Product) []string {
	out := make([]string, len(products))
	for i, p := range products {
		out[i] = p.ID
	}
	return out
}

func TestSearchRejectsQueryOutsideLimits(t *testing.T) {
	// FR-006: at least 2 characters; the API caps the query at 30.
	off := &fakeOFF{}
	search := application.NewSearch(newFakeStore(), off)
	for _, q := range []string{"", "a", " a ", "  ", "0123456789012345678901234567890"} {
		_, _, err := search.Execute(context.Background(), me, q)
		var invalid *domain.ValidationError
		if !errors.As(err, &invalid) || invalid.Field != domain.FieldQuery {
			t.Errorf("query %q: want *ValidationError on q, got %v", q, err)
		}
	}
	if len(off.queries) != 0 {
		t.Errorf("OFF asked %v for an invalid query", off.queries)
	}
}

func TestSearchOrdersOwnSharedOffAndHidesOthersPrivateProducts(t *testing.T) {
	// FR-006: own, shared, then OFF; a private product of another user is not returned.
	store := newFakeStore(
		ownProduct("a", me, "Skyr mine", "", false),
		ownProduct("b", other, "Skyr private", "", false),
		ownProduct("c", other, "Skyr shared", "", true),
	)
	off := &fakeOFF{products: []domain.Product{offProduct("d", "Skyr off", "11111111"), offProduct("e", "Skyr off 2", "22222222")}}
	got, unavailable, err := application.NewSearch(store, off).Execute(context.Background(), me, "  sky ")
	if err != nil || unavailable {
		t.Fatalf("err = %v, unavailable = %v", err, unavailable)
	}
	if fmt.Sprint(ids(got)) != "[a c d e]" {
		t.Errorf("results = %v, want [a c d e]", ids(got))
	}
	if fmt.Sprint(off.queries) != "[sky]" {
		t.Errorf("OFF asked %v, want the trimmed query", off.queries)
	}
}

func TestSearchLimitsResultsToThirty(t *testing.T) {
	var offProducts []domain.Product
	for i := 0; i < 40; i++ {
		offProducts = append(offProducts, offProduct(fmt.Sprintf("off-%02d", i), "Skyr", fmt.Sprintf("1000%04d", i)))
	}
	store := newFakeStore(ownProduct("mine", me, "Skyr mine", "", false))
	got, _, err := application.NewSearch(store, &fakeOFF{products: offProducts}).Execute(context.Background(), me, "skyr")
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != limits.SearchResultLimit || got[0].ID != "mine" {
		t.Errorf("got %d results starting with %s, want %d starting with mine", len(got), got[0].ID, limits.SearchResultLimit)
	}
}

func TestSearchTwoCharactersDoesNotAskOFF(t *testing.T) {
	// Q11: a 2-character query is answered from the database and does not raise the flag.
	store := newFakeStore(ownProduct("a", me, "Ser", "", false))
	off := &fakeOFF{err: application.ErrOFFUnavailable}
	got, unavailable, err := application.NewSearch(store, off).Execute(context.Background(), me, "se")
	if err != nil || unavailable || fmt.Sprint(ids(got)) != "[a]" {
		t.Errorf("got %v, unavailable = %v, err = %v", ids(got), unavailable, err)
	}
	if len(off.queries) != 0 {
		t.Errorf("OFF asked %v for a 2-character query", off.queries)
	}
}

func TestSearchOFFErrorKeepsOwnAndRaisesFlag(t *testing.T) {
	// Q3: OFF failing is not an API error; the own and shared products come back with the flag.
	store := newFakeStore(ownProduct("a", me, "Skyr mine", "", false))
	for _, offErr := range []error{application.ErrOFFUnavailable, errors.New("boom")} {
		got, unavailable, err := application.NewSearch(store, &fakeOFF{err: offErr}).Execute(context.Background(), me, "skyr")
		if err != nil || !unavailable || fmt.Sprint(ids(got)) != "[a]" {
			t.Errorf("OFF error %v: got %v, unavailable = %v, err = %v", offErr, ids(got), unavailable, err)
		}
	}
}

func TestSearchDatabaseErrorIsAnError(t *testing.T) {
	store := newFakeStore()
	store.err = errors.New("db down")
	if _, _, err := application.NewSearch(store, &fakeOFF{}).Execute(context.Background(), me, "skyr"); err == nil {
		t.Error("a database error must fail the search")
	}
}

func TestLookupBarcodeOrdersOwnSharedOff(t *testing.T) {
	// Q16: own first, then both shared products, then OFF.
	store := newFakeStore(
		ownProduct("shared-1", "u1", "Skyr 1", "12345678", true),
		ownProduct("shared-2", "u2", "Skyr 2", "12345678", true),
		ownProduct("mine", me, "Skyr mine", "12345678", false),
		ownProduct("private", other, "Hidden", "12345678", false),
	)
	off := &fakeOFF{products: []domain.Product{offProduct("off", "Skyr", "12345678")}}
	got, unavailable, err := application.NewLookupBarcode(store, off).Execute(context.Background(), me, "12345678")
	if err != nil || unavailable {
		t.Fatalf("err = %v, unavailable = %v", err, unavailable)
	}
	if fmt.Sprint(ids(got)) != "[mine shared-1 shared-2 off]" {
		t.Errorf("candidates = %v", ids(got))
	}
}

func TestLookupBarcodeOFFErrorKeepsOwnAndRaisesFlag(t *testing.T) {
	store := newFakeStore(ownProduct("mine", me, "Skyr mine", "12345678", false))
	got, unavailable, err := application.NewLookupBarcode(store, &fakeOFF{err: application.ErrOFFUnavailable}).Execute(context.Background(), me, "12345678")
	if err != nil || !unavailable || fmt.Sprint(ids(got)) != "[mine]" {
		t.Errorf("got %v, unavailable = %v, err = %v", ids(got), unavailable, err)
	}
}

func TestLookupBarcodeDatabaseErrorIsAnError(t *testing.T) {
	store := newFakeStore()
	store.err = errors.New("db down")
	if _, _, err := application.NewLookupBarcode(store, &fakeOFF{}).Execute(context.Background(), me, "12345678"); err == nil {
		t.Error("a database error must fail the lookup")
	}
}

func TestLookupBarcodeUnknownIsEmptyAndBadCodeIsRejected(t *testing.T) {
	off := &fakeOFF{}
	lookup := application.NewLookupBarcode(newFakeStore(), off)
	got, unavailable, err := lookup.Execute(context.Background(), me, "99999999")
	if err != nil || unavailable || len(got) != 0 {
		t.Errorf("unknown barcode: got %v, %v, %v, want an empty list", got, unavailable, err)
	}
	var invalid *domain.ValidationError
	if _, _, err := lookup.Execute(context.Background(), me, "12ab"); !errors.As(err, &invalid) {
		t.Errorf("bad code: want *ValidationError, got %v", err)
	}
	if fmt.Sprint(off.codes) != "[99999999]" {
		t.Errorf("OFF asked %v, want only the valid code", off.codes)
	}
}

func TestOpenFoodFactsIsAskedOnBehalfOfTheCaller(t *testing.T) { // SEC2: the budget is per user
	off := &fakeOFF{}
	ctx := context.Background()

	if _, _, err := application.NewSearch(newFakeStore(), off).Execute(ctx, me, "skyr"); err != nil {
		t.Fatal(err)
	}
	if _, _, err := application.NewLookupBarcode(newFakeStore(), off).Execute(ctx, other, "12345678"); err != nil {
		t.Fatal(err)
	}

	if len(off.users) != 2 || off.users[0] != me || off.users[1] != other {
		t.Fatalf("OFF was asked for %v; want [%s %s]", off.users, me, other)
	}
}
