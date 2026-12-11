package domain_test

import (
	"errors"
	"math"
	"strings"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

func TestValidateProductKey(t *testing.T) {
	tests := []struct {
		key string
		ok  bool
	}{
		{"off:5900000000000", true},
		{"own:11111111-1111-4111-8111-111111111111", true},
		{"off:", false},
		{"x:123456", false},
		{"123456789", false},
		{"", false},
		{"own:" + strings.Repeat("a", 77), false},
		{"own:" + strings.Repeat("a", 76), true},
	}
	for _, tc := range tests {
		t.Run(tc.key, func(t *testing.T) {
			err := domain.ValidateProductKey(tc.key)
			var invalid *domain.ValidationError
			if tc.ok && err != nil || !tc.ok && !errors.As(err, &invalid) {
				t.Fatalf("got %v; want ok=%v", err, tc.ok)
			}
		})
	}
}

func validRecent() domain.Recent {
	return domain.Recent{Key: "off:5900000000000", SnapshotSize: 100, Quantity: 80, Unit: "g", LastUsedAt: time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)}
}

func TestValidateRecentAcceptsValidRecent(t *testing.T) {
	if err := domain.ValidateRecent(validRecent()); err != nil {
		t.Fatalf("got %v; want nil", err)
	}
}

func TestValidateRecentRejects(t *testing.T) {
	tests := []struct {
		name  string
		edit  func(*domain.Recent)
		field domain.Field
	}{
		{"bad key", func(r *domain.Recent) { r.Key = "nope" }, domain.FieldProductKey},
		{"huge snapshot", func(r *domain.Recent) { r.SnapshotSize = domain.SnapshotMaxBytes + 1 }, domain.FieldSnapshot},
		{"quantity too small", func(r *domain.Recent) { r.Quantity = 0.05 }, domain.FieldQuantity},
		{"quantity too large", func(r *domain.Recent) { r.Quantity = 10001 }, domain.FieldQuantity},
		{"quantity NaN", func(r *domain.Recent) { r.Quantity = math.NaN() }, domain.FieldQuantity},
		{"unknown unit", func(r *domain.Recent) { r.Unit = "cup" }, domain.FieldUnit},
		{"no last used time", func(r *domain.Recent) { r.LastUsedAt = time.Time{} }, domain.FieldTimestamp},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			r := validRecent()
			tc.edit(&r)

			err := domain.ValidateRecent(r)

			var invalid *domain.ValidationError
			if !errors.As(err, &invalid) || invalid.Field != tc.field {
				t.Fatalf("got %v; want a ValidationError on %s", err, tc.field)
			}
		})
	}
}
