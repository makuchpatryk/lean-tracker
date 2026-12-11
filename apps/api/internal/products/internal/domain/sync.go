package domain

import (
	"fmt"
	"strings"
	"time"
	"unicode/utf8"

	"example.com/lean-tracker/apps/api/internal/kernel/limits"
)

// SnapshotMaxBytes caps the JSON of a favorite's or recent's product_snapshot. The server never reads
// the snapshot; the cap only stops a client from filling the table with it.
const SnapshotMaxBytes = 4096

// Extra fields of the sync records of favorites and recents, named as in the contract.
const (
	FieldProductKey Field = "product_key"
	FieldSnapshot   Field = "product_snapshot"
	FieldQuantity   Field = "last_quantity"
	FieldUnit       Field = "last_unit"
	FieldTimestamp  Field = "timestamp"
)

// ValidateProductKey checks the key of a favorite or recent: `off:{barcode}` or `own:{id}` (PRD §13).
func ValidateProductKey(key string) error {
	n := utf8.RuneCountInString(key)
	prefixed := strings.HasPrefix(key, "off:") || strings.HasPrefix(key, "own:")
	if !prefixed || n < limits.ProductKeyMin || n > limits.ProductKeyMax {
		return &ValidationError{Field: FieldProductKey, Reason: fmt.Sprintf("must be off: or own: and %d to %d characters", limits.ProductKeyMin, limits.ProductKeyMax)}
	}
	return nil
}

// ValidateSnapshotSize checks the size of an encoded product_snapshot.
func ValidateSnapshotSize(bytes int) error {
	if bytes > SnapshotMaxBytes {
		return &ValidationError{Field: FieldSnapshot, Reason: fmt.Sprintf("must be at most %d bytes", SnapshotMaxBytes)}
	}
	return nil
}

// Recent is the part of a recent product the server validates; the snapshot stays opaque.
type Recent struct {
	Key          string
	SnapshotSize int
	Quantity     float64
	Unit         string
	LastUsedAt   time.Time
}

// ValidateRecent checks a recent product: key, snapshot size, quantity 0.1 to 10000 (BR-003), a unit and
// the time it was last used.
func ValidateRecent(r Recent) error {
	if err := ValidateProductKey(r.Key); err != nil {
		return err
	}
	if err := ValidateSnapshotSize(r.SnapshotSize); err != nil {
		return err
	}
	if !inRange(r.Quantity, limits.QuantityMin, limits.QuantityMax) {
		return &ValidationError{Field: FieldQuantity, Reason: fmt.Sprintf("must be from %v to %v", limits.QuantityMin, limits.QuantityMax)}
	}
	if r.Unit != string(UnitGram) && r.Unit != string(UnitMillilitre) && r.Unit != "serving" {
		return &ValidationError{Field: FieldUnit, Reason: "must be g, ml or serving"}
	}
	if r.LastUsedAt.IsZero() {
		return &ValidationError{Field: FieldTimestamp, Reason: "is required"}
	}
	return nil
}
