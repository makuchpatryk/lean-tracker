// Package domain holds the diary rules the API enforces on synced entries and meals (BR-005), the
// quantity (BR-003), units (BR-006) and the product snapshot an entry carries (BR-007).
package domain

import (
	"fmt"
	"math"
	"time"
	"unicode/utf8"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// Meal is the id of a meal of the user (BR-005): a fixed key for a default meal, a uuid for a custom one.
// The server does not check that the meal exists: an entry written on a phone that has not yet seen a
// deletion is still accepted (see Meal in meal.go for the meals themselves).
type Meal string

// Source says where the snapshot of an entry came from.
type Source string

// Entry sources, named as in the contract.
const (
	SourceOff    Source = "off"
	SourceOwn    Source = "own"
	SourceManual Source = "manual"
)

// BaseUnit is the unit the values per 100 refer to.
type BaseUnit string

// Base units, named as in the contract.
const (
	UnitGram       BaseUnit = "g"
	UnitMillilitre BaseUnit = "ml"
)

// UnitServing is the entry unit that counts servings of the snapshot's serving size (BR-006).
const UnitServing = "serving"

// Entry is one food logged on a day: a snapshot of the product, a quantity in a unit, a meal and a date.
type Entry struct {
	ID          string
	Date        time.Time // a calendar date: the local day of the user (BR-004)
	Meal        Meal
	ProductName string
	Source      Source
	SourceRef   string // empty when none
	BaseUnit    BaseUnit
	Kcal        float64
	Protein     float64
	Fat         float64
	Carbs       float64
	Quantity    float64
	Unit        string // the base unit or UnitServing
	ServingSize *float64
	UpdatedAt   time.Time
	DeletedAt   *time.Time
}

// Field names an entry field as the contract spells it.
type Field string

// Entry fields, named as in the contract.
const (
	FieldID          Field = "id"
	FieldMeal        Field = "meal"
	FieldProductName Field = "product_name"
	FieldSource      Field = "source"
	FieldSourceRef   Field = "source_ref"
	FieldBaseUnit    Field = "base_unit"
	FieldKcal        Field = "kcal_per_100"
	FieldProtein     Field = "protein_per_100"
	FieldFat         Field = "fat_per_100"
	FieldCarbs       Field = "carbs_per_100"
	FieldQuantity    Field = "quantity"
	FieldUnit        Field = "unit"
	FieldServingSize Field = "serving_size"
	FieldUpdatedAt   Field = "updated_at"
)

// ValidationError reports the first field of an entry that breaks a rule.
type ValidationError struct {
	Field  Field
	Reason string
}

func (e *ValidationError) Error() string { return fmt.Sprintf("%s %s", e.Field, e.Reason) }

// Validate checks an entry against the rules of BR-003, BR-005 and BR-006 and the shape of its snapshot
// (BR-007) and returns the first failing field as *ValidationError. Snapshot values keep the product
// ranges so they fit the numeric columns. Fail fast at the boundary: sync input is untrusted.
func Validate(e Entry) error {
	checks := []func(Entry) *ValidationError{
		checkIdentity, checkMeal, checkSnapshot, checkQuantity, checkUnit,
	}
	for _, check := range checks {
		if err := check(e); err != nil {
			return err
		}
	}
	return nil
}

func checkIdentity(e Entry) *ValidationError {
	if e.ID == "" {
		return &ValidationError{FieldID, "is required"}
	}
	if e.UpdatedAt.IsZero() {
		return &ValidationError{FieldUpdatedAt, "is required"}
	}
	return nil
}

func checkMeal(e Entry) *ValidationError {
	if n := utf8.RuneCountInString(string(e.Meal)); n < limits.MealIDMin || n > limits.MealIDMax {
		return &ValidationError{FieldMeal, fmt.Sprintf("must be %d to %d characters", limits.MealIDMin, limits.MealIDMax)}
	}
	return nil
}

func checkSnapshot(e Entry) *ValidationError {
	if n := utf8.RuneCountInString(e.ProductName); n < limits.ProductNameMin || n > limits.ProductNameMax {
		return &ValidationError{FieldProductName, fmt.Sprintf("must be %d to %d characters", limits.ProductNameMin, limits.ProductNameMax)}
	}
	switch e.Source {
	case SourceOff, SourceOwn, SourceManual:
	default:
		return &ValidationError{FieldSource, "must be off, own or manual"}
	}
	if utf8.RuneCountInString(e.SourceRef) > limits.SourceRefMax {
		return &ValidationError{FieldSourceRef, fmt.Sprintf("must be at most %d characters", limits.SourceRefMax)}
	}
	if e.BaseUnit != UnitGram && e.BaseUnit != UnitMillilitre {
		return &ValidationError{FieldBaseUnit, "must be g or ml"}
	}
	ranges := []struct {
		field    Field
		value    float64
		min, max float64
	}{
		{FieldKcal, e.Kcal, limits.ProductKcalMin, limits.ProductKcalMax},
		{FieldProtein, e.Protein, limits.ProductMacroMin, limits.ProductMacroMax},
		{FieldFat, e.Fat, limits.ProductMacroMin, limits.ProductMacroMax},
		{FieldCarbs, e.Carbs, limits.ProductMacroMin, limits.ProductMacroMax},
	}
	for _, r := range ranges {
		if !inRange(r.value, r.min, r.max) {
			return &ValidationError{r.field, fmt.Sprintf("must be from %v to %v", r.min, r.max)}
		}
	}
	if e.ServingSize != nil && !inRange(*e.ServingSize, limits.ServingSizeMin, limits.ServingSizeMax) {
		return &ValidationError{FieldServingSize, fmt.Sprintf("must be from %v to %v", limits.ServingSizeMin, limits.ServingSizeMax)}
	}
	return nil
}

// checkQuantity enforces BR-003: 0.1 to 10000 with at most one decimal.
func checkQuantity(e Entry) *ValidationError {
	if !inRange(e.Quantity, limits.QuantityMin, limits.QuantityMax) || !hasOneDecimal(e.Quantity) {
		return &ValidationError{FieldQuantity, fmt.Sprintf("must be from %v to %v with at most %d decimal", limits.QuantityMin, limits.QuantityMax, limits.QuantityDecimals)}
	}
	return nil
}

// checkUnit enforces BR-006: the base unit of the snapshot, or serving when it has a serving size.
func checkUnit(e Entry) *ValidationError {
	switch {
	case e.Unit == UnitServing:
		if e.ServingSize == nil {
			return &ValidationError{FieldServingSize, "is required when the unit is serving"}
		}
	case e.Unit != string(e.BaseUnit):
		return &ValidationError{FieldUnit, "must be the base unit or serving"}
	}
	return nil
}

// inRange is written so that NaN fails it.
func inRange(v, lo, hi float64) bool { return v >= lo && v <= hi }

// hasOneDecimal reports whether v has at most limits.QuantityDecimals decimals, allowing for float error.
func hasOneDecimal(v float64) bool {
	scaled := v * math.Pow(10, limits.QuantityDecimals)
	return math.Abs(scaled-math.Round(scaled)) < 1e-6
}
