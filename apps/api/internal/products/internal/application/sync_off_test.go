package application_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

var (
	t1 = time.Date(2026, 12, 1, 10, 0, 0, 0, time.UTC)
	t2 = time.Date(2026, 12, 8, 10, 0, 0, 0, time.UTC)
)

func runSync(t *testing.T, store *fakeStore, locker *fakeLocker, at time.Time, records ...domain.OFFRecord) (application.SyncReport, error) {
	t.Helper()
	sync := application.NewSyncOFF(fakeSource{records}, store, locker, fixedClock{at})
	sync.BatchSize = 2
	return sync.Execute(context.Background())
}

func liveOFF(store *fakeStore, barcode string) (domain.Product, bool) {
	p, ok := store.products[domain.OFFID(barcode)]
	return p, ok && p.DeletedAt == nil
}

func TestSyncOFFStoresCompleteProductsAndHidesIncomplete(t *testing.T) {
	// FR-007, Q12 of the analysis: a product without kcal is saved hidden and reported as a gap.
	store := newFakeStore()
	report, err := runSync(t, store, &fakeLocker{}, t1,
		offRecord("11111111", "Skyr", ptr(63)),
		offRecord("22222222", "No kcal", nil),
		offRecord("short", "Bad code", ptr(10)),
	)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if report.Records != 2 || report.Skipped != 1 || report.Incomplete != 1 {
		t.Errorf("report = %+v", report)
	}
	if _, ok := liveOFF(store, "11111111"); !ok {
		t.Error("complete product must be visible")
	}
	if p, ok := store.products[domain.OFFID("22222222")]; !ok || p.DeletedAt == nil {
		t.Errorf("product without kcal must be stored hidden, got %+v (stored %v)", p, ok)
	}
}

func TestSyncOFFSavesInBatches(t *testing.T) {
	store := newFakeStore()
	_, err := runSync(t, store, &fakeLocker{}, t1,
		offRecord("11111111", "A", ptr(1)), offRecord("22222222", "B", ptr(1)), offRecord("33333333", "C", ptr(1)),
	)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(store.saves) != 2 || len(store.saves[0]) != 2 || len(store.saves[1]) != 1 {
		t.Errorf("saves = %d batches, want 2+1", len(store.saves))
	}
}

func TestSyncOFFRepeatedBarcodeInOneBatchKeepsLast(t *testing.T) {
	store := newFakeStore()
	_, err := runSync(t, store, &fakeLocker{}, t1, offRecord("11111111", "First", ptr(1)), offRecord("11111111", "Second", ptr(2)))
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if p, _ := liveOFF(store, "11111111"); p.Fields.Name != "Second" {
		t.Errorf("name = %q, want Second", p.Fields.Name)
	}
	if len(store.saves[0]) != 1 {
		t.Errorf("batch has %d rows, want 1", len(store.saves[0]))
	}
}

func TestSyncOFFOverwritesOnlyFieldsOutsideManualFields(t *testing.T) {
	// Q6: a manual fix survives a later sync per field; other fields follow OFF.
	store := newFakeStore()
	if _, err := runSync(t, store, &fakeLocker{}, t1, offRecord("11111111", "Skyr", ptr(63))); err != nil {
		t.Fatal(err)
	}
	fix := application.NewFixField(store, &fakeLocker{}, fixedClock{t1})
	if err := fix.Execute(context.Background(), "11111111", domain.FieldKcal, "70"); err != nil {
		t.Fatal(err)
	}

	changed := offRecord("11111111", "Skyr naturalny", ptr(65))
	if _, err := runSync(t, store, &fakeLocker{}, t2, changed); err != nil {
		t.Fatal(err)
	}

	p, _ := liveOFF(store, "11111111")
	if p.Fields.Kcal == nil || *p.Fields.Kcal != 70 {
		t.Errorf("kcal = %v, want the manual 70", p.Fields.Kcal)
	}
	if p.Fields.Name != "Skyr naturalny" {
		t.Errorf("name = %q, want the OFF value", p.Fields.Name)
	}
}

func TestSyncOFFSecondRunWithSameDumpChangesNothing(t *testing.T) {
	// Q7: the upsert is idempotent, so a repeated run leaves the same products.
	store := newFakeStore()
	dump := []domain.OFFRecord{offRecord("11111111", "A", ptr(1)), offRecord("22222222", "B", nil)}
	if _, err := runSync(t, store, &fakeLocker{}, t1, dump...); err != nil {
		t.Fatal(err)
	}
	first := map[string]domain.Product{}
	for id, p := range store.products {
		first[id] = p
	}

	report, err := runSync(t, store, &fakeLocker{}, t2, dump...)
	if err != nil {
		t.Fatal(err)
	}
	if report.Hidden != 0 || len(store.products) != len(first) {
		t.Errorf("report = %+v, products %d, want none hidden and %d products", report, len(store.products), len(first))
	}
	for id, p := range store.products {
		if p.Fields.Name != first[id].Fields.Name || (p.DeletedAt == nil) != (first[id].DeletedAt == nil) {
			t.Errorf("product %s changed: %+v -> %+v", id, first[id], p)
		}
	}
}

func TestSyncOFFHidesProductsGoneFromTheDump(t *testing.T) {
	// Q5: a product that disappeared from OFF is soft-deleted and returns when OFF has it again.
	store := newFakeStore()
	if _, err := runSync(t, store, &fakeLocker{}, t1, offRecord("11111111", "A", ptr(1)), offRecord("22222222", "B", ptr(1))); err != nil {
		t.Fatal(err)
	}
	report, err := runSync(t, store, &fakeLocker{}, t2, offRecord("11111111", "A", ptr(1)))
	if err != nil {
		t.Fatal(err)
	}
	if report.Hidden != 1 {
		t.Errorf("hidden = %d, want 1", report.Hidden)
	}
	if _, ok := liveOFF(store, "22222222"); ok {
		t.Error("product gone from OFF must be hidden")
	}

	if _, err := runSync(t, store, &fakeLocker{}, t2.Add(time.Hour), offRecord("11111111", "A", ptr(1)), offRecord("22222222", "B", ptr(1))); err != nil {
		t.Fatal(err)
	}
	if _, ok := liveOFF(store, "22222222"); !ok {
		t.Error("product back in OFF must be visible again")
	}
}

func TestSyncOFFProductThatLostKcalBecomesHidden(t *testing.T) {
	store := newFakeStore()
	if _, err := runSync(t, store, &fakeLocker{}, t1, offRecord("11111111", "A", ptr(1))); err != nil {
		t.Fatal(err)
	}
	if _, err := runSync(t, store, &fakeLocker{}, t2, offRecord("11111111", "A", nil)); err != nil {
		t.Fatal(err)
	}
	if _, ok := liveOFF(store, "11111111"); ok {
		t.Error("product that lost its kcal must be hidden")
	}
}

func TestSyncOFFEmptyDumpHidesNothing(t *testing.T) {
	store := newFakeStore()
	if _, err := runSync(t, store, &fakeLocker{}, t1, offRecord("11111111", "A", ptr(1))); err != nil {
		t.Fatal(err)
	}
	_, err := runSync(t, store, &fakeLocker{}, t2)
	if !errors.Is(err, application.ErrEmptyDump) {
		t.Fatalf("want ErrEmptyDump, got %v", err)
	}
	if _, ok := liveOFF(store, "11111111"); !ok {
		t.Error("an empty dump must not hide products")
	}
}

func TestSyncOFFStopsWhenLocked(t *testing.T) {
	// Q12: a second run ends at once and touches nothing.
	store := newFakeStore()
	_, err := runSync(t, store, &fakeLocker{held: true}, t1, offRecord("11111111", "A", ptr(1)))
	if !errors.Is(err, application.ErrLocked) {
		t.Fatalf("want ErrLocked, got %v", err)
	}
	if len(store.products) != 0 {
		t.Error("a locked run must not write")
	}
}

func TestSyncOFFReleasesTheLock(t *testing.T) {
	locker := &fakeLocker{}
	if _, err := runSync(t, newFakeStore(), locker, t1, offRecord("11111111", "A", ptr(1))); err != nil {
		t.Fatal(err)
	}
	if locker.unlocked != 1 {
		t.Errorf("unlock called %d times, want 1", locker.unlocked)
	}
}

func inCountry(r domain.OFFRecord, tags ...string) domain.OFFRecord {
	r.Countries = tags
	return r
}

func TestSyncOFFWithCountryImportsOnlyProductsListingIt(t *testing.T) {
	// M8 / Q8: --country limits the import; a product with no countries is outside every country.
	store := newFakeStore()
	locker := &fakeLocker{}
	sync := application.NewSyncOFF(fakeSource{[]domain.OFFRecord{
		inCountry(offRecord("11111111", "Skyr", ptr(63)), "en:france", "en:poland"),
		inCountry(offRecord("22222222", "Brie", ptr(330)), "en:france"),
		offRecord("33333333", "No country", ptr(10)),
	}}, store, locker, fixedClock{t1})
	sync.Country = "Poland"
	report, err := sync.Execute(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if report.Records != 1 {
		t.Errorf("records = %d, want 1", report.Records)
	}
	if _, ok := liveOFF(store, "11111111"); !ok {
		t.Error("product listing poland must be imported")
	}
	for _, code := range []string{"22222222", "33333333"} {
		if _, ok := store.products[domain.OFFID(code)]; ok {
			t.Errorf("product %s is outside the country and must not be imported", code)
		}
	}
}

func TestSyncOFFWithoutCountryImportsEverything(t *testing.T) {
	store := newFakeStore()
	report, err := runSync(t, store, &fakeLocker{}, t1,
		inCountry(offRecord("11111111", "A", ptr(1)), "en:poland"),
		offRecord("22222222", "B", ptr(1)),
	)
	if err != nil || report.Records != 2 {
		t.Fatalf("report = %+v, err = %v; want both records", report, err)
	}
}

func TestSyncOFFWithCountryNobodyListsIsAnEmptyDump(t *testing.T) {
	// A mistyped country must fail loudly and hide nothing.
	store := newFakeStore()
	sync := application.NewSyncOFF(fakeSource{[]domain.OFFRecord{
		inCountry(offRecord("11111111", "A", ptr(1)), "en:poland"),
	}}, store, &fakeLocker{}, fixedClock{t1})
	sync.Country = "polland"
	if _, err := sync.Execute(context.Background()); !errors.Is(err, application.ErrEmptyDump) {
		t.Fatalf("want ErrEmptyDump, got %v", err)
	}
}
