package domain

import (
	"fmt"
	"strconv"
)

// ErrUnfixableField means a field cannot be set by hand: the barcode is the key of an OFF product and
// is not a data field to correct.
type ErrUnfixableField struct{ Field Field }

func (e *ErrUnfixableField) Error() string {
	return fmt.Sprintf("products: field %q cannot be fixed", e.Field)
}

// ParseField returns the field named by s, or false when s names no product field.
func ParseField(s string) (Field, bool) {
	for _, f := range ownFields {
		if string(f) == s {
			return f, true
		}
	}
	return "", false
}

// ApplyFix sets one field of an OFF product from text typed by the author (offsync --fix) and checks
// the new value against the limits of FR-008. An empty value clears brand and serving size.
// It returns *ErrUnfixableField for the barcode and *ValidationError for a value that does not parse
// or is out of range.
func ApplyFix(f Fields, field Field, value string) (Fields, error) {
	switch field {
	case FieldName:
		f.Name = value
	case FieldBrand:
		f.Brand = value
	case FieldBaseUnit:
		f.BaseUnit = BaseUnit(value)
	case FieldKcal, FieldProtein, FieldFat, FieldCarbs, FieldServingSize:
		if field == FieldServingSize && value == "" {
			f.ServingSize = nil
			break
		}
		n, err := strconv.ParseFloat(value, 64)
		if err != nil {
			return Fields{}, &ValidationError{Field: field, Reason: "must be a number"}
		}
		switch field {
		case FieldKcal:
			f.Kcal = &n
		case FieldProtein:
			f.Protein = n
		case FieldFat:
			f.Fat = n
		case FieldCarbs:
			f.Carbs = n
		default:
			f.ServingSize = &n
		}
	default:
		return Fields{}, &ErrUnfixableField{Field: field}
	}
	if err := checkField(f, field); err != nil {
		return Fields{}, err
	}
	return f, nil
}

// WithManualField returns manual with field added once.
func WithManualField(manual []Field, field Field) []Field {
	for _, m := range manual {
		if m == field {
			return manual
		}
	}
	return append(append([]Field(nil), manual...), field)
}
