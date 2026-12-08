// Package domain holds the products rules: the product model and its limits (FR-008), the Open Food
// Facts mapping (FR-007), the per-field merge that protects manual fixes, visibility (BR-009) and the
// order of barcode candidates (FR-005).
package domain

import (
	"errors"
	"fmt"
	"time"
	"unicode/utf8"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// Source says where a product comes from: the Open Food Facts import or a user's own product.
type Source string

// Product sources, named as in the contract.
const (
	SourceOff Source = "off"
	SourceOwn Source = "own"
)

// BaseUnit is the unit the values per 100 refer to (BR-006).
type BaseUnit string

// Base units, named as in the contract.
const (
	UnitGram       BaseUnit = "g"
	UnitMillilitre BaseUnit = "ml"
)

// Field names a product field as the contract, the database and offsync --fix spell it.
type Field string

// Product fields. The manual_fields column stores these names.
const (
	FieldName        Field = "name"
	FieldBrand       Field = "brand"
	FieldBarcode     Field = "barcode"
	FieldBaseUnit    Field = "base_unit"
	FieldKcal        Field = "kcal_per_100"
	FieldProtein     Field = "protein_per_100"
	FieldFat         Field = "fat_per_100"
	FieldCarbs       Field = "carbs_per_100"
	FieldServingSize Field = "serving_size"
	// FieldQuery names the search query in validation errors; it is not a stored field.
	FieldQuery Field = "q"
)

// Fields is the data of a product that a user or the OFF import supplies.
//
// Name is empty and Kcal is nil only for an incomplete OFF product, which stays hidden until an author
// fixes it (see Missing). An own product is always complete (ValidateOwn).
type Fields struct {
	Name        string
	Brand       string // empty when unknown
	Barcode     string // empty when none
	BaseUnit    BaseUnit
	Kcal        *float64
	Protein     float64
	Fat         float64
	Carbs       float64
	ServingSize *float64 // in the base unit; nil when unknown
}

// Complete reports whether the product has what a diary entry needs: a name and kcal (FR-007).
func (f Fields) Complete() bool { return len(f.Missing()) == 0 }

// Missing lists the required fields the product lacks, in report order.
func (f Fields) Missing() []Field {
	var missing []Field
	if f.Name == "" {
		missing = append(missing, FieldName)
	}
	if f.Kcal == nil {
		missing = append(missing, FieldKcal)
	}
	return missing
}

// Product is a stored product.
type Product struct {
	ID           string
	Source       Source
	OwnerID      string // empty for an OFF product
	Fields       Fields
	IsShared     bool
	ManualFields []Field // fields an author fixed by hand; the OFF sync leaves them alone
	UpdatedAt    time.Time
	// DeletedAt is set for a deleted own product and for an OFF product that is hidden: gone from OFF
	// or incomplete (no name or kcal). A product with DeletedAt set is invisible to users.
	DeletedAt *time.Time
}

// Domain errors, mapped to contract codes only in transport (AD5).
var (
	// ErrNotFound means no product visible to the caller has that id.
	ErrNotFound = errors.New("products: not found")
	// ErrForbidden means the product is visible to the caller but is not theirs to change (BR-009).
	ErrForbidden = errors.New("products: not the author")
	// ErrDuplicateBarcode means the owner already has a live product with that barcode.
	ErrDuplicateBarcode = errors.New("products: duplicate barcode")
	// ErrIDTaken means a product with the client-chosen id exists already.
	ErrIDTaken = errors.New("products: id already used")
)

// ValidationError reports the first field of an own product that breaks its limit (FR-008).
type ValidationError struct {
	Field  Field
	Reason string
}

func (e *ValidationError) Error() string { return fmt.Sprintf("%s %s", e.Field, e.Reason) }

// ownFields are the fields ValidateOwn checks, in the order it reports them.
var ownFields = []Field{
	FieldName, FieldBrand, FieldBarcode, FieldBaseUnit, FieldKcal,
	FieldProtein, FieldFat, FieldCarbs, FieldServingSize,
}

// ValidateOwn checks a user-entered product against the limits of FR-008 and returns the first
// failing field as *ValidationError. Name and kcal are required.
func ValidateOwn(f Fields) error {
	for _, field := range ownFields {
		if err := checkField(f, field); err != nil {
			return err
		}
	}
	return nil
}

// checkField validates one field of f against its limit (FR-008).
func checkField(f Fields, field Field) error {
	fail := func(format string, args ...any) error {
		return &ValidationError{Field: field, Reason: fmt.Sprintf(format, args...)}
	}
	switch field {
	case FieldName:
		if n := utf8.RuneCountInString(f.Name); n < limits.ProductNameMin || n > limits.ProductNameMax {
			return fail("must be %d to %d characters", limits.ProductNameMin, limits.ProductNameMax)
		}
	case FieldBrand:
		if utf8.RuneCountInString(f.Brand) > limits.ProductBrandMax {
			return fail("must be at most %d characters", limits.ProductBrandMax)
		}
	case FieldBarcode:
		if f.Barcode != "" && !IsBarcode(f.Barcode) {
			return fail("must be %d to %d digits", limits.BarcodeMin, limits.BarcodeMax)
		}
	case FieldBaseUnit:
		if f.BaseUnit != UnitGram && f.BaseUnit != UnitMillilitre {
			return fail("must be g or ml")
		}
	case FieldKcal:
		if f.Kcal == nil || !inRange(*f.Kcal, limits.ProductKcalMin, limits.ProductKcalMax) {
			return fail("must be from %d to %d", limits.ProductKcalMin, limits.ProductKcalMax)
		}
	case FieldProtein, FieldFat, FieldCarbs:
		value := map[Field]float64{FieldProtein: f.Protein, FieldFat: f.Fat, FieldCarbs: f.Carbs}[field]
		if !inRange(value, limits.ProductMacroMin, limits.ProductMacroMax) {
			return fail("must be from %d to %d", limits.ProductMacroMin, limits.ProductMacroMax)
		}
	case FieldServingSize:
		if f.ServingSize != nil && !inRange(*f.ServingSize, limits.ServingSizeMin, limits.ServingSizeMax) {
			return fail("must be from %v to %v", limits.ServingSizeMin, limits.ServingSizeMax)
		}
	}
	return nil
}

// IsBarcode reports whether s is 8 to 13 digits, the barcode shape of FR-005 and FR-008.
func IsBarcode(s string) bool {
	if len(s) < limits.BarcodeMin || len(s) > limits.BarcodeMax {
		return false
	}
	for i := 0; i < len(s); i++ {
		if s[i] < '0' || s[i] > '9' {
			return false
		}
	}
	return true
}

// inRange is written so that NaN fails it.
func inRange(v, lo, hi float64) bool { return v >= lo && v <= hi }

// Visible reports whether userID may see p: any OFF product, the user's own products and other
// users' shared products (BR-001, BR-009). Deleted products are filtered by the repository.
func Visible(p Product, userID string) bool {
	return p.Source == SourceOff || p.OwnerID == userID || p.IsShared
}

// CanEdit reports whether userID may change or delete p: only the author of an own product (BR-009).
func CanEdit(p Product, userID string) bool {
	return p.Source == SourceOwn && p.OwnerID == userID
}
