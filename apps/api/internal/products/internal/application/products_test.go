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

func validFields() domain.Fields {
	return domain.Fields{Name: "Skyr", Barcode: "12345678", BaseUnit: domain.UnitGram, Kcal: ptr(63), Protein: 11}
}

func TestCreateOwnIsPrivateByDefaultAndStampsTime(t *testing.T) {
	// FR-008: saved without changing the toggle, is_shared is false.
	store := newFakeStore()
	create := application.NewCreateOwn(store, fixedClock{t1})
	p, err := create.Execute(context.Background(), me, "id-1", validFields(), false)
	if err != nil {
		t.Fatal(err)
	}
	stored := store.products["id-1"]
	if p.IsShared || stored.IsShared || stored.OwnerID != me || stored.Source != domain.SourceOwn || !stored.UpdatedAt.Equal(t1) {
		t.Errorf("stored = %+v", stored)
	}
}

func TestCreateOwnRejectsInvalidFieldsBeforeTheRepository(t *testing.T) {
	store := newFakeStore()
	f := validFields()
	f.Kcal = ptr(10000)
	_, err := application.NewCreateOwn(store, fixedClock{t1}).Execute(context.Background(), me, "id-1", f, false)
	var invalid *domain.ValidationError
	if !errors.As(err, &invalid) || invalid.Field != domain.FieldKcal {
		t.Fatalf("want *ValidationError on kcal, got %v", err)
	}
	if len(store.products) != 0 {
		t.Error("invalid product must not be stored")
	}
}

func TestCreateOwnDuplicateBarcodeOfTheSameOwner(t *testing.T) {
	store := newFakeStore(ownProduct("a", me, "Old", "12345678", false))
	create := application.NewCreateOwn(store, fixedClock{t1})
	if _, err := create.Execute(context.Background(), me, "id-2", validFields(), false); !errors.Is(err, domain.ErrDuplicateBarcode) {
		t.Errorf("same owner: want ErrDuplicateBarcode, got %v", err)
	}
	if _, err := create.Execute(context.Background(), other, "id-3", validFields(), false); err != nil {
		t.Errorf("another owner may use the barcode: %v", err)
	}
}

func TestUpdateOwnChangesDataAndSharing(t *testing.T) {
	// BR-009: the author switches is_shared at any time.
	store := newFakeStore(ownProduct("a", me, "Old", "", true))
	update := application.NewUpdateOwn(store, fixedClock{t2})
	f := validFields()
	f.Name = "New"
	if _, err := update.Execute(context.Background(), me, "a", f, false); err != nil {
		t.Fatal(err)
	}
	p := store.products["a"]
	if p.Fields.Name != "New" || p.IsShared || p.OwnerID != me || !p.UpdatedAt.Equal(t2) {
		t.Errorf("product = %+v", p)
	}
}

func TestUpdateAndDeleteOwnAuthorization(t *testing.T) {
	// BR-009: only the author edits or deletes. Another user's shared product is forbidden, their
	// private product does not exist for the caller.
	store := newFakeStore(
		ownProduct("shared", other, "Shared", "", true),
		ownProduct("private", other, "Private", "", false),
		offProduct("off", "OFF", "11111111"),
	)
	update := application.NewUpdateOwn(store, fixedClock{t2})
	del := application.NewDeleteOwn(store, fixedClock{t2})
	ctx := context.Background()
	tests := []struct {
		id   string
		want error
	}{{"shared", domain.ErrForbidden}, {"private", domain.ErrNotFound}, {"off", domain.ErrForbidden}, {"missing", domain.ErrNotFound}}
	for _, tc := range tests {
		if _, err := update.Execute(ctx, me, tc.id, validFields(), false); !errors.Is(err, tc.want) {
			t.Errorf("update %s: want %v, got %v", tc.id, tc.want, err)
		}
		if err := del.Execute(ctx, me, tc.id); !errors.Is(err, tc.want) {
			t.Errorf("delete %s: want %v, got %v", tc.id, tc.want, err)
		}
	}
	if store.products["shared"].DeletedAt != nil || store.products["shared"].Fields.Name != "Shared" {
		t.Error("a forbidden call must not change the product")
	}
}

func TestDeleteOwnSoftDeletes(t *testing.T) {
	store := newFakeStore(ownProduct("a", me, "Mine", "", false))
	if err := application.NewDeleteOwn(store, fixedClock{t2}).Execute(context.Background(), me, "a"); err != nil {
		t.Fatal(err)
	}
	p := store.products["a"]
	if p.DeletedAt == nil || !p.DeletedAt.Equal(t2) {
		t.Errorf("DeletedAt = %v, want %v", p.DeletedAt, t2)
	}
	if _, err := store.Get(context.Background(), me, "a"); !errors.Is(err, domain.ErrNotFound) {
		t.Error("a deleted product must not be found")
	}
}

func TestCreateOwnRejectsAnIdThatIsTaken(t *testing.T) {
	store := newFakeStore(ownProduct("id-1", other, "Theirs", "", false))
	f := validFields()
	f.Barcode = ""
	_, err := application.NewCreateOwn(store, fixedClock{t1}).Execute(context.Background(), me, "id-1", f, false)
	if !errors.Is(err, domain.ErrIDTaken) {
		t.Fatalf("want ErrIDTaken, got %v", err)
	}
	if store.products["id-1"].OwnerID != other {
		t.Error("the existing product must not change")
	}
}
