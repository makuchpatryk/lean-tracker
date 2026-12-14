package domain

import (
	"fmt"
	"strings"
	"time"
	"unicode/utf8"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// MealRecord is one meal of a user's list (BR-005, FR-013). Name is nil for a default meal that still has
// its translated name; the app shows that name. A deleted meal is a tombstone (DeletedAt).
type MealRecord struct {
	ID        string
	Name      *string
	Position  int
	UpdatedAt time.Time
	DeletedAt *time.Time
}

// MealField names a meal field as the contract spells it.
type MealField string

// Meal fields, named as in the contract.
const (
	MealFieldID        MealField = "id"
	MealFieldName      MealField = "name"
	MealFieldPosition  MealField = "position"
	MealFieldUpdatedAt MealField = "updated_at"
)

// MealValidationError reports the first field of a meal that breaks a rule.
type MealValidationError struct {
	Field  MealField
	Reason string
}

func (e *MealValidationError) Error() string { return fmt.Sprintf("%s %s", e.Field, e.Reason) }

// mealIDReason is the message of a meal id that breaks the length rule.
var mealIDReason = fmt.Sprintf("must be %d to %d characters", limits.MealIDMin, limits.MealIDMax)

// ValidMealID reports whether id is a meal id of 1 to 64 characters. The meals of a user need not contain
// it: an entry may name a meal this server has not seen (BR-005).
func ValidMealID(id string) bool {
	n := utf8.RuneCountInString(id)
	return n >= limits.MealIDMin && n <= limits.MealIDMax
}

// ValidateMeal checks a meal against the limits: an id of 1 to 64 characters, a name (when set) of 1 to 40
// characters after trimming, a position from 0 to 999 and an updated_at. Sync input is untrusted.
func ValidateMeal(m MealRecord) error {
	if !ValidMealID(m.ID) {
		return &MealValidationError{MealFieldID, mealIDReason}
	}
	if m.Name != nil {
		n := utf8.RuneCountInString(strings.TrimSpace(*m.Name))
		if n < limits.MealNameMin || n > limits.MealNameMax {
			return &MealValidationError{MealFieldName, fmt.Sprintf("must be %d to %d characters", limits.MealNameMin, limits.MealNameMax)}
		}
	}
	if m.Position < limits.MealPositionMin || m.Position > limits.MealPositionMax {
		return &MealValidationError{MealFieldPosition, fmt.Sprintf("must be from %d to %d", limits.MealPositionMin, limits.MealPositionMax)}
	}
	if m.UpdatedAt.IsZero() {
		return &MealValidationError{MealFieldUpdatedAt, "is required"}
	}
	return nil
}
