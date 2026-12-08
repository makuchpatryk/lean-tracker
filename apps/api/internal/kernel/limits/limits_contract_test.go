package limits_test

import (
	"testing"

	"github.com/getkin/kin-openapi/openapi3"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// TestGoalLimitsEqualContract holds the Go constants equal to the Settings schema in the
// contract (AD6, BR-003).
func TestGoalLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	schema := doc.Components.Schemas["Settings"]
	if schema == nil || schema.Value == nil {
		t.Fatal("schema Settings missing from the contract")
	}
	tests := []struct {
		property string
		min, max int
	}{
		{"goal_kcal", limits.GoalKcalMin, limits.GoalKcalMax},
		{"goal_protein_g", limits.GoalMacroMin, limits.GoalMacroMax},
		{"goal_fat_g", limits.GoalMacroMin, limits.GoalMacroMax},
		{"goal_carbs_g", limits.GoalMacroMin, limits.GoalMacroMax},
	}
	for _, tc := range tests {
		t.Run(tc.property, func(t *testing.T) {
			prop := schema.Value.Properties[tc.property]
			if prop == nil || prop.Value == nil {
				t.Fatalf("property %s missing from Settings", tc.property)
			}
			if prop.Value.Min == nil || prop.Value.Max == nil {
				t.Fatalf("%s has no minimum/maximum in the contract", tc.property)
			}
			if got := int(*prop.Value.Min); got != tc.min {
				t.Errorf("%s minimum: contract %d, limits %d", tc.property, got, tc.min)
			}
			if got := int(*prop.Value.Max); got != tc.max {
				t.Errorf("%s maximum: contract %d, limits %d", tc.property, got, tc.max)
			}
		})
	}
}

// TestProductLimitsEqualContract holds the product constants equal to the ProductInput schema and the
// search query parameter in the contract (AD6, FR-008, FR-006).
func TestProductLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	schema := doc.Components.Schemas["ProductInput"]
	if schema == nil || schema.Value == nil {
		t.Fatal("schema ProductInput missing from the contract")
	}
	prop := func(name string) *openapi3.Schema {
		t.Helper()
		p := schema.Value.Properties[name]
		if p == nil || p.Value == nil {
			t.Fatalf("property %s missing from ProductInput", name)
		}
		return p.Value
	}
	length := func(name string, min uint64, max uint64) {
		t.Helper()
		s := prop(name)
		if s.MinLength != min {
			t.Errorf("%s minLength: contract %d, limits %d", name, s.MinLength, min)
		}
		if s.MaxLength == nil || *s.MaxLength != max {
			t.Errorf("%s maxLength: contract %v, limits %d", name, s.MaxLength, max)
		}
	}
	number := func(name string, min, max float64) {
		t.Helper()
		s := prop(name)
		if s.Min == nil || s.Max == nil {
			t.Fatalf("%s has no minimum/maximum in the contract", name)
		}
		if *s.Min != min || *s.Max != max {
			t.Errorf("%s range: contract %v-%v, limits %v-%v", name, *s.Min, *s.Max, min, max)
		}
	}
	length("name", limits.ProductNameMin, limits.ProductNameMax)
	length("barcode", limits.BarcodeMin, limits.BarcodeMax)
	if got := prop("brand").MaxLength; got == nil || *got != limits.ProductBrandMax {
		t.Errorf("brand maxLength: contract %v, limits %d", got, limits.ProductBrandMax)
	}
	number("kcal_per_100", limits.ProductKcalMin, limits.ProductKcalMax)
	for _, name := range []string{"protein_per_100", "fat_per_100", "carbs_per_100"} {
		number(name, limits.ProductMacroMin, limits.ProductMacroMax)
	}
	number("serving_size", limits.ServingSizeMin, limits.ServingSizeMax)

	search := doc.Paths.Find("/v1/products/search").Get.Parameters[0].Value.Schema.Value
	if search.MinLength != limits.SearchQueryMin || search.MaxLength == nil || *search.MaxLength != limits.SearchQueryMax {
		t.Errorf("search q length: contract %d-%v, limits %d-%d", search.MinLength, search.MaxLength, limits.SearchQueryMin, limits.SearchQueryMax)
	}
}
