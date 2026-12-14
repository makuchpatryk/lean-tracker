package domain_test

import (
	"errors"
	"math"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/diary/internal/domain"
)

func valid() domain.Entry {
	return domain.Entry{
		ID: "11111111-1111-4111-8111-111111111111", Date: time.Date(2026, 12, 10, 0, 0, 0, 0, time.UTC),
		Meal: "lunch", ProductName: "Oats", Source: domain.SourceOff, SourceRef: "5900000000000",
		BaseUnit: domain.UnitGram, Kcal: 370, Protein: 13, Fat: 7, Carbs: 60,
		Quantity: 80, Unit: "g", UpdatedAt: time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC),
	}
}

func ptr(v float64) *float64 { return &v }

func TestValidateAcceptsValidEntry(t *testing.T) {
	if err := domain.Validate(valid()); err != nil {
		t.Fatalf("got %v; want nil", err)
	}
}

func TestValidateAcceptsServingWithServingSize(t *testing.T) {
	e := valid()
	e.Unit, e.ServingSize, e.Quantity = "serving", ptr(30), 1.5

	if err := domain.Validate(e); err != nil {
		t.Fatalf("got %v; want nil", err)
	}
}

func TestValidateRejects(t *testing.T) {
	tests := []struct {
		name  string
		edit  func(*domain.Entry)
		field domain.Field
	}{
		{"empty meal", func(e *domain.Entry) { e.Meal = "" }, domain.FieldMeal},
		{"meal id over 64 characters", func(e *domain.Entry) { e.Meal = domain.Meal(strings.Repeat("m", 65)) }, domain.FieldMeal},
		{"empty product name", func(e *domain.Entry) { e.ProductName = "" }, domain.FieldProductName},
		{"product name over 120 characters", func(e *domain.Entry) { e.ProductName = strings.Repeat("ż", 121) }, domain.FieldProductName},
		{"unknown source", func(e *domain.Entry) { e.Source = "web" }, domain.FieldSource},
		{"source_ref over 64 characters", func(e *domain.Entry) { e.SourceRef = strings.Repeat("1", 65) }, domain.FieldSourceRef},
		{"unknown base unit", func(e *domain.Entry) { e.BaseUnit = "oz" }, domain.FieldBaseUnit},
		{"negative kcal", func(e *domain.Entry) { e.Kcal = -1 }, domain.FieldKcal},
		{"kcal over 9999", func(e *domain.Entry) { e.Kcal = 10000 }, domain.FieldKcal},
		{"protein over 100", func(e *domain.Entry) { e.Protein = 100.1 }, domain.FieldProtein},
		{"NaN fat", func(e *domain.Entry) { e.Fat = math.NaN() }, domain.FieldFat},
		{"carbs below 0", func(e *domain.Entry) { e.Carbs = -0.1 }, domain.FieldCarbs},
		{"serving size below 0.1", func(e *domain.Entry) { e.ServingSize = ptr(0.05) }, domain.FieldServingSize},
		{"quantity below 0.1", func(e *domain.Entry) { e.Quantity = 0 }, domain.FieldQuantity},
		{"quantity above 10000", func(e *domain.Entry) { e.Quantity = 10000.1 }, domain.FieldQuantity},
		{"quantity with two decimals", func(e *domain.Entry) { e.Quantity = 1.25 }, domain.FieldQuantity},
		{"quantity NaN", func(e *domain.Entry) { e.Quantity = math.NaN() }, domain.FieldQuantity},
		{"unit that is not the base unit", func(e *domain.Entry) { e.Unit = "ml" }, domain.FieldUnit},
		{"serving without serving size", func(e *domain.Entry) { e.Unit = "serving" }, domain.FieldServingSize},
		{"missing id", func(e *domain.Entry) { e.ID = "" }, domain.FieldID},
		{"missing updated_at", func(e *domain.Entry) { e.UpdatedAt = time.Time{} }, domain.FieldUpdatedAt},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			e := valid()
			tc.edit(&e)

			err := domain.Validate(e)

			var ve *domain.ValidationError
			if !errors.As(err, &ve) || ve.Field != tc.field {
				t.Fatalf("got %v; want a ValidationError on %s", err, tc.field)
			}
		})
	}
}

func TestValidateAcceptsQuantityBoundaries(t *testing.T) {
	for _, q := range []float64{0.1, 0.3, 10000, 123.4} {
		e := valid()
		e.Quantity = q
		if err := domain.Validate(e); err != nil {
			t.Errorf("quantity %v: got %v; want nil", q, err)
		}
	}
}

func TestValidateAcceptsAnyMealIDInRange(t *testing.T) {
	for _, id := range []string{"breakfast", "second_breakfast", "7f0c2b5e-4f3b-4c3e-9a55-0d3f6a1b2c3d", "Przekąska", strings.Repeat("m", 64)} {
		e := valid()
		e.Meal = domain.Meal(id)
		if err := domain.Validate(e); err != nil {
			t.Errorf("Validate(meal %q) = %v, want nil", id, err)
		}
	}
}
