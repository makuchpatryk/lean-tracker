package domain_test

import (
	"errors"
	"strings"
	"testing"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

func ptr(v float64) *float64 { return &v }

// valid returns fields that pass ValidateOwn; a test changes the one value under test.
func valid() domain.Fields {
	return domain.Fields{Name: "Skyr", BaseUnit: domain.UnitGram, Kcal: ptr(63), Protein: 11, Fat: 0.2, Carbs: 4}
}

func TestValidateOwnLimits(t *testing.T) {
	// FR-008: name 1-120, brand 0-80, barcode 8-13 digits, kcal 0-9999, macros 0-100, serving 0.1-10000.
	tests := []struct {
		name  string
		edit  func(*domain.Fields)
		field domain.Field // empty: accepted
	}{
		{"valid", func(*domain.Fields) {}, ""},
		{"name empty", func(f *domain.Fields) { f.Name = "" }, domain.FieldName},
		{"name 120 runes", func(f *domain.Fields) { f.Name = strings.Repeat("ż", 120) }, ""},
		{"name 121 runes", func(f *domain.Fields) { f.Name = strings.Repeat("ż", 121) }, domain.FieldName},
		{"brand 80", func(f *domain.Fields) { f.Brand = strings.Repeat("a", 80) }, ""},
		{"brand 81", func(f *domain.Fields) { f.Brand = strings.Repeat("a", 81) }, domain.FieldBrand},
		{"barcode none", func(f *domain.Fields) { f.Barcode = "" }, ""},
		{"barcode 7 digits", func(f *domain.Fields) { f.Barcode = "1234567" }, domain.FieldBarcode},
		{"barcode 8 digits", func(f *domain.Fields) { f.Barcode = "12345678" }, ""},
		{"barcode 13 digits", func(f *domain.Fields) { f.Barcode = "1234567890123" }, ""},
		{"barcode 14 digits", func(f *domain.Fields) { f.Barcode = "12345678901234" }, domain.FieldBarcode},
		{"barcode letters", func(f *domain.Fields) { f.Barcode = "1234567a" }, domain.FieldBarcode},
		{"unit ml", func(f *domain.Fields) { f.BaseUnit = domain.UnitMillilitre }, ""},
		{"unit oz", func(f *domain.Fields) { f.BaseUnit = "oz" }, domain.FieldBaseUnit},
		{"kcal missing", func(f *domain.Fields) { f.Kcal = nil }, domain.FieldKcal},
		{"kcal -1", func(f *domain.Fields) { f.Kcal = ptr(-1) }, domain.FieldKcal},
		{"kcal 0", func(f *domain.Fields) { f.Kcal = ptr(0) }, ""},
		{"kcal 9999", func(f *domain.Fields) { f.Kcal = ptr(9999) }, ""},
		{"kcal 9999.1", func(f *domain.Fields) { f.Kcal = ptr(9999.1) }, domain.FieldKcal},
		{"protein 100", func(f *domain.Fields) { f.Protein = 100 }, ""},
		{"protein 100.1", func(f *domain.Fields) { f.Protein = 100.1 }, domain.FieldProtein},
		{"fat -0.1", func(f *domain.Fields) { f.Fat = -0.1 }, domain.FieldFat},
		{"carbs 101", func(f *domain.Fields) { f.Carbs = 101 }, domain.FieldCarbs},
		{"serving none", func(f *domain.Fields) { f.ServingSize = nil }, ""},
		{"serving 0.1", func(f *domain.Fields) { f.ServingSize = ptr(0.1) }, ""},
		{"serving 0.09", func(f *domain.Fields) { f.ServingSize = ptr(0.09) }, domain.FieldServingSize},
		{"serving 10000", func(f *domain.Fields) { f.ServingSize = ptr(10000) }, ""},
		{"serving 10001", func(f *domain.Fields) { f.ServingSize = ptr(10001) }, domain.FieldServingSize},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			f := valid()
			tc.edit(&f)
			err := domain.ValidateOwn(f)
			if tc.field == "" {
				if err != nil {
					t.Fatalf("unexpected error: %v", err)
				}
				return
			}
			var invalid *domain.ValidationError
			if !errors.As(err, &invalid) {
				t.Fatalf("want *ValidationError, got %v", err)
			}
			if invalid.Field != tc.field {
				t.Errorf("field = %s, want %s", invalid.Field, tc.field)
			}
		})
	}
}

func TestVisibleAndCanEdit(t *testing.T) {
	// BR-001, BR-009: private own products are visible only to the author; shared ones to everyone;
	// only the author edits.
	const me, other = "user-me", "user-other"
	tests := []struct {
		name     string
		product  domain.Product
		visible  bool
		editable bool
	}{
		{"off product", domain.Product{Source: domain.SourceOff}, true, false},
		{"my private product", domain.Product{Source: domain.SourceOwn, OwnerID: me}, true, true},
		{"my shared product", domain.Product{Source: domain.SourceOwn, OwnerID: me, IsShared: true}, true, true},
		{"other's private product", domain.Product{Source: domain.SourceOwn, OwnerID: other}, false, false},
		{"other's shared product", domain.Product{Source: domain.SourceOwn, OwnerID: other, IsShared: true}, true, false},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := domain.Visible(tc.product, me); got != tc.visible {
				t.Errorf("Visible = %v, want %v", got, tc.visible)
			}
			if got := domain.CanEdit(tc.product, me); got != tc.editable {
				t.Errorf("CanEdit = %v, want %v", got, tc.editable)
			}
		})
	}
}

func TestMissingListsNameAndKcal(t *testing.T) {
	f := domain.Fields{}
	got := f.Missing()
	if len(got) != 2 || got[0] != domain.FieldName || got[1] != domain.FieldKcal {
		t.Fatalf("Missing = %v, want [name kcal_per_100]", got)
	}
	if f.Complete() {
		t.Error("empty fields must not be complete")
	}
	if !valid().Complete() {
		t.Error("valid fields must be complete")
	}
}

func TestApplyFixSetsFieldAndChecksLimits(t *testing.T) {
	// offsync --fix: one field from text, validated against FR-008.
	base := domain.Fields{Barcode: "5901234123457", BaseUnit: domain.UnitGram}
	tests := []struct {
		name    string
		field   domain.Field
		value   string
		wantErr bool
		check   func(domain.Fields) bool
	}{
		{"kcal 52", domain.FieldKcal, "52", false, func(f domain.Fields) bool { return f.Kcal != nil && *f.Kcal == 52 }},
		{"kcal not a number", domain.FieldKcal, "abc", true, nil},
		{"kcal too high", domain.FieldKcal, "10000", true, nil},
		{"name", domain.FieldName, "Skyr", false, func(f domain.Fields) bool { return f.Name == "Skyr" }},
		{"name empty", domain.FieldName, "", true, nil},
		{"unit ml", domain.FieldBaseUnit, "ml", false, func(f domain.Fields) bool { return f.BaseUnit == domain.UnitMillilitre }},
		{"unit oz", domain.FieldBaseUnit, "oz", true, nil},
		{"protein 101", domain.FieldProtein, "101", true, nil},
		{"serving cleared", domain.FieldServingSize, "", false, func(f domain.Fields) bool { return f.ServingSize == nil }},
		{"serving 0", domain.FieldServingSize, "0", true, nil},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got, err := domain.ApplyFix(base, tc.field, tc.value)
			if tc.wantErr {
				var invalid *domain.ValidationError
				if !errors.As(err, &invalid) || invalid.Field != tc.field {
					t.Fatalf("want *ValidationError for %s, got %v", tc.field, err)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if !tc.check(got) {
				t.Errorf("fields = %+v", got)
			}
		})
	}
}

func TestApplyFixRejectsBarcode(t *testing.T) {
	_, err := domain.ApplyFix(domain.Fields{}, domain.FieldBarcode, "12345678")
	var unfixable *domain.ErrUnfixableField
	if !errors.As(err, &unfixable) {
		t.Fatalf("want *ErrUnfixableField, got %v", err)
	}
}

func TestParseField(t *testing.T) {
	if f, ok := domain.ParseField("kcal_per_100"); !ok || f != domain.FieldKcal {
		t.Errorf("ParseField(kcal_per_100) = %v, %v", f, ok)
	}
	if _, ok := domain.ParseField("calories"); ok {
		t.Error("unknown name must not parse")
	}
}

func TestWithManualFieldAddsOnce(t *testing.T) {
	got := domain.WithManualField(domain.WithManualField(nil, domain.FieldKcal), domain.FieldKcal)
	if len(got) != 1 || got[0] != domain.FieldKcal {
		t.Errorf("manual fields = %v, want [kcal_per_100]", got)
	}
}
