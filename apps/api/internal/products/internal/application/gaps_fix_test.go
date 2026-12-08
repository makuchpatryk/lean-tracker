package application_test

import (
	"context"
	"errors"
	"testing"

	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

func TestGapsReportListsOnlyIncompleteOFFProducts(t *testing.T) {
	store := newFakeStore()
	if _, err := runSync(t, store, &fakeLocker{}, t1,
		offRecord("11111111", "Complete", ptr(1)),
		offRecord("22222222", "No kcal", nil),
		offRecord("33333333", "", ptr(5)),
	); err != nil {
		t.Fatal(err)
	}

	var got []string
	report := application.NewGapsReport(store, &fakeLocker{})
	err := report.Execute(context.Background(), func(p domain.Product) error {
		got = append(got, p.Fields.Barcode)
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != 2 || got[0] != "22222222" || got[1] != "33333333" {
		t.Errorf("gaps = %v, want [22222222 33333333]", got)
	}
}

func TestGapsReportStopsWhenLocked(t *testing.T) {
	report := application.NewGapsReport(newFakeStore(), &fakeLocker{held: true})
	err := report.Execute(context.Background(), func(domain.Product) error { return nil })
	if !errors.Is(err, application.ErrLocked) {
		t.Fatalf("want ErrLocked, got %v", err)
	}
}

func TestFixFieldMakesProductVisibleAndProtectsTheField(t *testing.T) {
	// Q13, Q14: --fix kcal makes the product visible and records the field in manual_fields.
	store := newFakeStore()
	if _, err := runSync(t, store, &fakeLocker{}, t1, offRecord("22222222", "No kcal", nil)); err != nil {
		t.Fatal(err)
	}
	fix := application.NewFixField(store, &fakeLocker{}, fixedClock{t2})

	if err := fix.Execute(context.Background(), "22222222", domain.FieldKcal, "120"); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	p, ok := liveOFF(store, "22222222")
	if !ok {
		t.Fatal("product with name and kcal must be visible after the fix")
	}
	if *p.Fields.Kcal != 120 || len(p.ManualFields) != 1 || p.ManualFields[0] != domain.FieldKcal {
		t.Errorf("product = %+v", p)
	}
	if _, err := runSync(t, store, &fakeLocker{}, t2, offRecord("22222222", "No kcal", nil)); err != nil {
		t.Fatal(err)
	}
	if p, ok := liveOFF(store, "22222222"); !ok || *p.Fields.Kcal != 120 {
		t.Errorf("a later sync must keep the fixed kcal, got %+v (visible %v)", p, ok)
	}
}

func TestFixFieldKeepsProductHiddenWhileIncomplete(t *testing.T) {
	store := newFakeStore()
	if _, err := runSync(t, store, &fakeLocker{}, t1, offRecord("22222222", "", nil)); err != nil {
		t.Fatal(err)
	}
	fix := application.NewFixField(store, &fakeLocker{}, fixedClock{t2})
	if err := fix.Execute(context.Background(), "22222222", domain.FieldKcal, "120"); err != nil {
		t.Fatal(err)
	}
	if _, ok := liveOFF(store, "22222222"); ok {
		t.Error("product without a name must stay hidden")
	}
}

func TestFixFieldErrors(t *testing.T) {
	store := newFakeStore()
	if _, err := runSync(t, store, &fakeLocker{}, t1, offRecord("22222222", "No kcal", nil)); err != nil {
		t.Fatal(err)
	}
	fix := func(locker *fakeLocker) *application.FixField {
		return application.NewFixField(store, locker, fixedClock{t2})
	}
	ctx := context.Background()

	if err := fix(&fakeLocker{}).Execute(ctx, "99999999", domain.FieldKcal, "1"); !errors.Is(err, domain.ErrNotFound) {
		t.Errorf("unknown barcode: want ErrNotFound, got %v", err)
	}
	var invalid *domain.ValidationError
	if err := fix(&fakeLocker{}).Execute(ctx, "22222222", domain.FieldKcal, "20000"); !errors.As(err, &invalid) {
		t.Errorf("out of range: want *ValidationError, got %v", err)
	}
	var unfixable *domain.ErrUnfixableField
	if err := fix(&fakeLocker{}).Execute(ctx, "22222222", domain.FieldBarcode, "12345678"); !errors.As(err, &unfixable) {
		t.Errorf("barcode: want *ErrUnfixableField, got %v", err)
	}
	if err := fix(&fakeLocker{held: true}).Execute(ctx, "22222222", domain.FieldKcal, "1"); !errors.Is(err, application.ErrLocked) {
		t.Errorf("locked: want ErrLocked, got %v", err)
	}
	if p := store.products[domain.OFFID("22222222")]; p.Fields.Kcal != nil {
		t.Error("a failed fix must not change the product")
	}
}
