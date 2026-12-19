package domain_test

import (
	"math"
	"regexp"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

func record() domain.OFFRecord {
	return domain.OFFRecord{
		Code: "5901234123457", Name: "Skyr naturalny", Brands: "Piątnica, Other", QuantityUnit: "g",
		Kcal: ptr(52), Protein: ptr(11), Fat: ptr(0.2), Carbs: ptr(4), ServingQuantity: ptr(150),
	}
}

func TestMapOFFMapsFields(t *testing.T) {
	// FR-007: energy-kcal_100g 52 maps to kcal 52; brands to the first brand; serving_quantity to serving.
	f, ok := domain.MapOFF(record())
	if !ok {
		t.Fatal("record must map")
	}
	if f.Name != "Skyr naturalny" || f.Brand != "Piątnica" || f.Barcode != "5901234123457" {
		t.Errorf("text fields = %+v", f)
	}
	if f.Kcal == nil || *f.Kcal != 52 || f.Protein != 11 || f.Fat != 0.2 || f.Carbs != 4 {
		t.Errorf("values = %+v", f)
	}
	if f.ServingSize == nil || *f.ServingSize != 150 {
		t.Errorf("serving = %v, want 150", f.ServingSize)
	}
	if !f.Complete() {
		t.Error("a record with name and kcal must be complete")
	}
}

func TestMapOFFBaseUnit(t *testing.T) {
	// FR-007: ml when product_quantity_unit is ml or l, otherwise g.
	tests := map[string]domain.BaseUnit{
		"ml": domain.UnitMillilitre, "l": domain.UnitMillilitre, "L": domain.UnitMillilitre,
		"g": domain.UnitGram, "": domain.UnitGram, "kg": domain.UnitGram,
	}
	for unit, want := range tests {
		r := record()
		r.QuantityUnit = unit
		f, _ := domain.MapOFF(r)
		if f.BaseUnit != want {
			t.Errorf("unit %q -> %s, want %s", unit, f.BaseUnit, want)
		}
	}
}

func TestMapOFFMissingMacrosAreZero(t *testing.T) {
	// FR-007: missing protein, fat or carbohydrates map to 0.
	r := record()
	r.Protein, r.Fat, r.Carbs = nil, nil, nil
	f, _ := domain.MapOFF(r)
	if f.Protein != 0 || f.Fat != 0 || f.Carbs != 0 || !f.Complete() {
		t.Errorf("fields = %+v, want zero macros and complete", f)
	}
}

func TestMapOFFRoundsValuesToOneDecimal(t *testing.T) {
	// The server stores the snapshot of an entry with one decimal, so the API returns the same precision.
	r := record()
	r.Kcal, r.Protein, r.Fat, r.Carbs, r.ServingQuantity = ptr(52.38), ptr(3.45), ptr(0.2), ptr(100.04), ptr(33.33)
	f, _ := domain.MapOFF(r)
	if f.Kcal == nil || *f.Kcal != 52.4 || f.Protein != 3.5 || f.Fat != 0.2 || f.Carbs != 100 {
		t.Errorf("values = %+v, want kcal 52.4, protein 3.5, fat 0.2, carbs 100", f)
	}
	if f.ServingSize == nil || *f.ServingSize != 33.3 {
		t.Errorf("serving = %v, want 33.3", f.ServingSize)
	}
}

func TestMapOFFChecksRangesAfterRounding(t *testing.T) {
	// 9999.96 rounds to 10000, out of range: no kcal. -0.04 rounds to 0, in range: carbs 0, not "-0".
	r := record()
	r.Kcal, r.Carbs = ptr(9999.96), ptr(-0.04)
	f, _ := domain.MapOFF(r)
	if f.Kcal != nil || f.Complete() {
		t.Errorf("kcal = %v, want none and incomplete", f.Kcal)
	}
	if f.Carbs != 0 || math.Signbit(f.Carbs) {
		t.Errorf("carbs = %v, want +0", f.Carbs)
	}
}

func TestMapOFFIncompleteRecords(t *testing.T) {
	// FR-007: no name or no kcal means the product is incomplete (goes to the gaps report).
	noKcal := record()
	noKcal.Kcal = nil
	noName := record()
	noName.Name = "  "
	badKcal := record()
	badKcal.Kcal = ptr(10000)
	tests := []struct {
		name string
		rec  domain.OFFRecord
		want []domain.Field
	}{
		{"no kcal", noKcal, []domain.Field{domain.FieldKcal}},
		{"kcal out of range", badKcal, []domain.Field{domain.FieldKcal}},
		{"no name", noName, []domain.Field{domain.FieldName}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			f, ok := domain.MapOFF(tc.rec)
			if !ok {
				t.Fatal("record with a barcode must map")
			}
			got := f.Missing()
			if len(got) != len(tc.want) || got[0] != tc.want[0] {
				t.Errorf("Missing = %v, want %v", got, tc.want)
			}
		})
	}
}

func TestMapOFFRejectsUnusableBarcode(t *testing.T) {
	for _, code := range []string{"", "1234567", "12345678901234", "12ab5678"} {
		r := record()
		r.Code = code
		if _, ok := domain.MapOFF(r); ok {
			t.Errorf("code %q must not map", code)
		}
	}
}

func TestMapOFFTruncatesLongText(t *testing.T) {
	r := record()
	r.Name = strings.Repeat("a", 200)
	r.Brands = strings.Repeat("b", 200)
	f, _ := domain.MapOFF(r)
	if len([]rune(f.Name)) != 120 || len([]rune(f.Brand)) != 80 {
		t.Errorf("name %d, brand %d runes, want 120 and 80", len([]rune(f.Name)), len([]rune(f.Brand)))
	}
}

func TestOFFIDIsStableUUID(t *testing.T) {
	id := domain.OFFID("5901234123457")
	if id != domain.OFFID("5901234123457") {
		t.Error("id must be stable for one barcode")
	}
	if id == domain.OFFID("5901234123458") {
		t.Error("different barcodes must give different ids")
	}
	if !regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$`).MatchString(id) {
		t.Errorf("id %q is not a UUID", id)
	}
}

func TestOFFRecordInCountry(t *testing.T) {
	r := record()
	r.Countries = []string{"en:france", "en:poland"}
	if !r.InCountry("en:poland") || r.InCountry("en:germany") {
		t.Errorf("InCountry on %v is wrong", r.Countries)
	}
	if record().InCountry("en:poland") {
		t.Error("a record without countries is in no country")
	}
}

func TestOFFProductDropsIncompleteRecords(t *testing.T) {
	// FR-007: a record without a usable barcode, name or kcal is dropped, not shown.
	at := time.Date(2026, 12, 18, 10, 0, 0, 0, time.UTC)
	p, ok := domain.OFFProduct(record(), at)
	if !ok || p.ID != domain.OFFID("5901234123457") || p.Source != domain.SourceOff || !p.UpdatedAt.Equal(at) || !p.Fields.Complete() {
		t.Fatalf("complete record = %+v, %v", p, ok)
	}
	noKcal, noName, noCode := record(), record(), record()
	noKcal.Kcal = nil
	noName.Name = " "
	noCode.Code = "12"
	for name, r := range map[string]domain.OFFRecord{"no kcal": noKcal, "no name": noName, "bad code": noCode} {
		if _, ok := domain.OFFProduct(r, at); ok {
			t.Errorf("%s must be dropped", name)
		}
	}
}

func TestOrderOFFPutsPolandFirstAndKeepsOrderInGroups(t *testing.T) {
	// Q18: products sold in Poland come first; inside each group Open Food Facts' order stays.
	mk := func(code string, countries ...string) domain.OFFRecord {
		r := record()
		r.Code, r.Countries = code, countries
		return r
	}
	in := []domain.OFFRecord{
		mk("10000001", "en:france"), mk("10000002", "en:poland", "en:germany"), mk("10000003"),
		mk("10000004", "en:poland"), mk("10000005", "en:germany"),
	}
	var got []string
	for _, r := range domain.OrderOFF(in) {
		got = append(got, r.Code)
	}
	want := []string{"10000002", "10000004", "10000001", "10000003", "10000005"}
	if strings.Join(got, ",") != strings.Join(want, ",") {
		t.Errorf("order = %v, want %v", got, want)
	}
	if in[0].Code != "10000001" {
		t.Error("input must not be reordered in place")
	}
}
