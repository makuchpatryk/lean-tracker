package domain_test

import (
	"regexp"
	"strings"
	"testing"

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

func TestMergeOFFKeepsManualFields(t *testing.T) {
	// A manual fix survives a later sync per field; the other fields follow OFF.
	current := domain.Fields{Name: "Skyr", Barcode: "5901234123457", BaseUnit: domain.UnitGram, Kcal: ptr(70), Protein: 10, Fat: 1, Carbs: 3}
	incoming, _ := domain.MapOFF(record())
	merged := domain.MergeOFF(current, incoming, []domain.Field{domain.FieldKcal, domain.FieldName})
	if merged.Kcal == nil || *merged.Kcal != 70 || merged.Name != "Skyr" {
		t.Errorf("manual fields changed: %+v", merged)
	}
	if merged.Protein != 11 || merged.Fat != 0.2 || merged.Carbs != 4 || merged.Brand != "Piątnica" {
		t.Errorf("other fields did not follow OFF: %+v", merged)
	}
}

func TestMergeOFFWithoutManualFieldsTakesIncoming(t *testing.T) {
	current := domain.Fields{Name: "Old", Barcode: "5901234123457", BaseUnit: domain.UnitGram, Kcal: ptr(70)}
	incoming, _ := domain.MapOFF(record())
	merged := domain.MergeOFF(current, incoming, nil)
	if merged.Name != incoming.Name || merged.Kcal == nil || *merged.Kcal != *incoming.Kcal {
		t.Errorf("merged = %+v, want %+v", merged, incoming)
	}
}

func TestMergeOFFLosingKcalMakesProductIncomplete(t *testing.T) {
	// Q5: a product that lost its kcal in OFF becomes incomplete (hidden) unless the author fixed kcal.
	current := domain.Fields{Name: "Skyr", Barcode: "5901234123457", BaseUnit: domain.UnitGram, Kcal: ptr(70)}
	r := record()
	r.Kcal = nil
	incoming, _ := domain.MapOFF(r)
	if merged := domain.MergeOFF(current, incoming, nil); merged.Complete() {
		t.Error("product that lost its kcal must be incomplete")
	}
	if merged := domain.MergeOFF(current, incoming, []domain.Field{domain.FieldKcal}); !merged.Complete() {
		t.Error("author-fixed kcal must keep the product complete")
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

func TestCountryTag(t *testing.T) {
	// The operator types a country name; OFF lists tags like en:poland in countries_tags.
	tests := map[string]string{
		"poland": "en:poland", " Poland ": "en:poland", "en:poland": "en:poland",
		"United States": "en:united-states", "": "", "   ": "", "en:": "",
	}
	for in, want := range tests {
		if got := domain.CountryTag(in); got != want {
			t.Errorf("CountryTag(%q) = %q, want %q", in, got, want)
		}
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
