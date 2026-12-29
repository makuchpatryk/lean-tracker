package limits_test

import (
	"testing"
	"time"

	"github.com/getkin/kin-openapi/openapi3"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// TestGoalLimitsEqualContract holds the Go constants equal to the SyncSettings schema in the
// contract (AD6, BR-003).
func TestGoalLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	schema := doc.Components.Schemas["SyncSettings"]
	if schema == nil || schema.Value == nil {
		t.Fatal("schema SyncSettings missing from the contract")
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
				t.Fatalf("property %s missing from SyncSettings", tc.property)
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

// TestProductLimitsEqualContract holds the product constants equal to the SyncOwnProduct schema and the
// search query parameter in the contract (AD6, FR-008, FR-006).
func TestProductLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	schema := doc.Components.Schemas["SyncOwnProduct"]
	if schema == nil || schema.Value == nil {
		t.Fatal("schema SyncOwnProduct missing from the contract")
	}
	prop := func(name string) *openapi3.Schema {
		t.Helper()
		p := schema.Value.Properties[name]
		if p == nil || p.Value == nil {
			t.Fatalf("property %s missing from SyncOwnProduct", name)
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

// TestSyncLimitsEqualContract holds the sync constants equal to the schemas of the sync routes: the
// record caps of a push and of a page, the product key, the entry quantity and source_ref (AD6, FR-013).
func TestSyncLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	prop := func(schema, name string) *openapi3.Schema {
		t.Helper()
		s := doc.Components.Schemas[schema]
		if s == nil || s.Value == nil {
			t.Fatalf("schema %s missing from the contract", schema)
		}
		p := s.Value.Properties[name]
		if p == nil || p.Value == nil {
			t.Fatalf("property %s missing from %s", name, schema)
		}
		return p.Value
	}
	maxItems := func(schema, name string, want uint64) {
		t.Helper()
		got := prop(schema, name).MaxItems
		if got == nil || *got != want {
			t.Errorf("%s.%s maxItems: contract %v, limits %d", schema, name, got, want)
		}
	}
	for _, name := range []string{"entries", "products", "favorites", "recents"} {
		maxItems("SyncPush", name, limits.SyncPushMax)
		maxItems("SyncChanges", name, limits.SyncPageMax)
	}
	maxItems("SyncPushResult", "rejected", limits.SyncPushMax)
	maxItems("SyncEntryPage", "items", limits.SyncPageMax)

	for _, schema := range []string{"SyncFavorite", "SyncRecent"} {
		key := prop(schema, "product_key")
		if key.MinLength != limits.ProductKeyMin || key.MaxLength == nil || *key.MaxLength != limits.ProductKeyMax {
			t.Errorf("%s.product_key length: contract %d-%v, limits %d-%d", schema, key.MinLength, key.MaxLength, limits.ProductKeyMin, limits.ProductKeyMax)
		}
	}
	quantity := prop("SyncEntry", "quantity")
	if quantity.Min == nil || quantity.Max == nil || *quantity.Min != limits.QuantityMin || *quantity.Max != limits.QuantityMax {
		t.Errorf("SyncEntry.quantity range: contract %v-%v, limits %v-%v", quantity.Min, quantity.Max, limits.QuantityMin, limits.QuantityMax)
	}
	recentQuantity := prop("SyncRecent", "last_quantity")
	if recentQuantity.Min == nil || recentQuantity.Max == nil || *recentQuantity.Min != limits.QuantityMin || *recentQuantity.Max != limits.QuantityMax {
		t.Errorf("SyncRecent.last_quantity range: contract %v-%v, limits %v-%v", recentQuantity.Min, recentQuantity.Max, limits.QuantityMin, limits.QuantityMax)
	}
	if ref := prop("SyncEntry", "source_ref").MaxLength; ref == nil || *ref != limits.SourceRefMax {
		t.Errorf("SyncEntry.source_ref maxLength: contract %v, limits %d", ref, limits.SourceRefMax)
	}
	name := prop("SyncEntry", "product_name")
	if name.MinLength != limits.ProductNameMin || name.MaxLength == nil || *name.MaxLength != limits.ProductNameMax {
		t.Errorf("SyncEntry.product_name length: contract %d-%v, limits %d-%d", name.MinLength, name.MaxLength, limits.ProductNameMin, limits.ProductNameMax)
	}
}

// TestMealLimitsEqualContract holds the meal constants equal to the SyncMeal schema in the contract (AD6).
func TestMealLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	schema := doc.Components.Schemas["SyncMeal"]
	if schema == nil || schema.Value == nil {
		t.Fatal("schema SyncMeal missing from the contract")
	}
	prop := func(name string) *openapi3.Schema {
		t.Helper()
		p := schema.Value.Properties[name]
		if p == nil || p.Value == nil {
			t.Fatalf("property %s missing from SyncMeal", name)
		}
		return p.Value
	}
	for name, want := range map[string][2]uint64{"id": {limits.MealIDMin, limits.MealIDMax}, "name": {limits.MealNameMin, limits.MealNameMax}} {
		s := prop(name)
		if s.MinLength != want[0] || s.MaxLength == nil || *s.MaxLength != want[1] {
			t.Errorf("%s length: contract %d..%v, limits %d..%d", name, s.MinLength, s.MaxLength, want[0], want[1])
		}
	}
	pos := prop("position")
	if pos.Min == nil || pos.Max == nil || int(*pos.Min) != limits.MealPositionMin || int(*pos.Max) != limits.MealPositionMax {
		t.Errorf("position range: contract %v..%v, limits %d..%d", pos.Min, pos.Max, limits.MealPositionMin, limits.MealPositionMax)
	}
}

// TestSyncUserLimitsEqualContract holds the per-user caps equal to x-user-limits of the SyncPush schema (AD6, SEC1).
func TestSyncUserLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	schema := doc.Components.Schemas["SyncPush"]
	if schema == nil || schema.Value == nil {
		t.Fatal("schema SyncPush missing from the contract")
	}
	raw, ok := schema.Value.Extensions["x-user-limits"].(map[string]any)
	if !ok {
		t.Fatalf("SyncPush has no x-user-limits object in the contract, got %T", schema.Value.Extensions["x-user-limits"])
	}
	want := map[string]int{
		"entries":           limits.SyncEntriesMax,
		"products":          limits.SyncOwnProductsMax,
		"favorites":         limits.SyncFavoritesMax,
		"meals":             limits.SyncMealsMax,
		"pushes_per_minute": limits.SyncPushPerMinute,
	}
	if len(raw) != len(want) {
		t.Errorf("x-user-limits has %d keys, limits has %d", len(raw), len(want))
	}
	for key, limit := range want {
		got, ok := raw[key].(float64)
		if !ok {
			t.Errorf("x-user-limits.%s missing or not a number: %v (%T)", key, raw[key], raw[key])
			continue
		}
		if int(got) != limit {
			t.Errorf("x-user-limits.%s: contract %d, limits %d", key, int(got), limit)
		}
	}
}

// TestLoginLimitsEqualContract holds the sign-in limits equal to x-login-limits of the AuthSignIn schema (AD6).
func TestLoginLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	schema := doc.Components.Schemas["AuthSignIn"]
	if schema == nil || schema.Value == nil {
		t.Fatal("schema AuthSignIn missing from the contract")
	}
	raw, ok := schema.Value.Extensions["x-login-limits"].(map[string]any)
	if !ok {
		t.Fatalf("AuthSignIn has no x-login-limits object in the contract, got %T", schema.Value.Extensions["x-login-limits"])
	}
	want := map[string]int{
		"attempts_per_account": limits.LoginAttemptsPerAccount,
		"attempts_per_ip":      limits.LoginAttemptsPerIP,
		"window_minutes":       int(limits.LoginWindow / time.Minute),
	}
	if len(raw) != len(want) {
		t.Errorf("x-login-limits has %d keys, limits has %d", len(raw), len(want))
	}
	for key, limit := range want {
		if got, ok := raw[key].(float64); !ok || int(got) != limit {
			t.Errorf("x-login-limits.%s: contract %v, limits %d", key, raw[key], limit)
		}
	}
}

// TestAuthFieldLimitsEqualContract holds the lengths of the auth fields equal to the Auth* schemas (AD6).
func TestAuthFieldLimitsEqualContract(t *testing.T) {
	doc, err := openapi3.NewLoader().LoadFromFile("../../../openapi.yaml")
	if err != nil {
		t.Fatalf("load contract: %v", err)
	}
	for _, tc := range []struct {
		schema, property string
		min, max         uint64
	}{
		{"AuthSignUp", "email", limits.EmailMin, limits.EmailMax},
		{"AuthSignUp", "password", limits.PasswordMin, limits.PasswordMax},
		{"AuthSignUp", "device_key", limits.DeviceKeyMin, limits.DeviceKeyMax},
		{"AuthSignIn", "email", limits.EmailMin, limits.EmailMax},
		{"AuthSignIn", "password", limits.PasswordMin, limits.PasswordMax},
		{"AuthOauthStart", "device_key", limits.DeviceKeyMin, limits.DeviceKeyMax},
		{"AuthExchange", "code", 1, limits.AuthCodeMax},
		{"AuthExchange", "state", 1, limits.AuthStateMax},
		{"AuthExchange", "device_key", limits.DeviceKeyMin, limits.DeviceKeyMax},
		{"AuthRefresh", "refresh_token", 1, limits.RefreshTokenMax},
		{"AuthReset", "email", limits.EmailMin, limits.EmailMax},
		{"AuthReset", "device_key", limits.DeviceKeyMin, limits.DeviceKeyMax},
		{"AuthNewPassword", "password", limits.PasswordMin, limits.PasswordMax},
	} {
		schema := doc.Components.Schemas[tc.schema]
		if schema == nil || schema.Value == nil || schema.Value.Properties[tc.property] == nil {
			t.Errorf("%s.%s missing from the contract", tc.schema, tc.property)
			continue
		}
		s := schema.Value.Properties[tc.property].Value
		if s.MinLength != tc.min || s.MaxLength == nil || *s.MaxLength != tc.max {
			t.Errorf("%s.%s length: contract %d-%v, limits %d-%d", tc.schema, tc.property, s.MinLength, s.MaxLength, tc.min, tc.max)
		}
	}
}
