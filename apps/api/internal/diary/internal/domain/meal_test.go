package domain_test

import (
	"errors"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/diary/internal/domain"
)

func validMeal() domain.MealRecord {
	name := "Lunch at work"
	return domain.MealRecord{ID: "lunch", Name: &name, Position: 2, UpdatedAt: time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)}
}

func TestValidateMealAcceptsDefaultWithoutName(t *testing.T) {
	m := validMeal()
	m.Name = nil

	if err := domain.ValidateMeal(m); err != nil {
		t.Fatalf("got %v; want nil", err)
	}
}

func TestValidateMealAcceptsValidMeal(t *testing.T) {
	if err := domain.ValidateMeal(validMeal()); err != nil {
		t.Fatalf("got %v; want nil", err)
	}
}

func TestValidateMealRejects(t *testing.T) {
	str := func(s string) *string { return &s }
	tests := []struct {
		name  string
		edit  func(*domain.MealRecord)
		field domain.MealField
	}{
		{"empty id", func(m *domain.MealRecord) { m.ID = "" }, domain.MealFieldID},
		{"id over 64 characters", func(m *domain.MealRecord) { m.ID = strings.Repeat("a", 65) }, domain.MealFieldID},
		{"blank name", func(m *domain.MealRecord) { m.Name = str("   ") }, domain.MealFieldName},
		{"name over 40 characters", func(m *domain.MealRecord) { m.Name = str(strings.Repeat("ż", 41)) }, domain.MealFieldName},
		{"negative position", func(m *domain.MealRecord) { m.Position = -1 }, domain.MealFieldPosition},
		{"position over 999", func(m *domain.MealRecord) { m.Position = 1000 }, domain.MealFieldPosition},
		{"no updated_at", func(m *domain.MealRecord) { m.UpdatedAt = time.Time{} }, domain.MealFieldUpdatedAt},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			m := validMeal()
			tc.edit(&m)

			err := domain.ValidateMeal(m)

			var verr *domain.MealValidationError
			if !errors.As(err, &verr) || verr.Field != tc.field {
				t.Fatalf("got %v; want a MealValidationError on %s", err, tc.field)
			}
		})
	}
}

func TestValidateMealAcceptsLimits(t *testing.T) {
	name := strings.Repeat("ż", 40)
	m := domain.MealRecord{ID: strings.Repeat("a", 64), Name: &name, Position: 999, UpdatedAt: time.Now()}

	if err := domain.ValidateMeal(m); err != nil {
		t.Fatalf("got %v; want nil", err)
	}
}
