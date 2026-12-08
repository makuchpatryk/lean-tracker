package application

import (
	"context"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// GapsReport lists the OFF products that lack a name or kcal, hidden from users until fixed.
type GapsReport struct {
	store  SyncStore
	locker Locker
}

// NewGapsReport returns the use case reading from store under locker.
func NewGapsReport(store SyncStore, locker Locker) *GapsReport {
	return &GapsReport{store: store, locker: locker}
}

// Execute calls emit for every incomplete OFF product, so the caller can stream a CSV. It returns
// ErrLocked at once when another offsync run holds the lock.
func (u *GapsReport) Execute(ctx context.Context, emit func(domain.Product) error) error {
	unlock, acquired, err := u.locker.TryLock(ctx)
	if err != nil {
		return err
	}
	if !acquired {
		return ErrLocked
	}
	defer unlock()
	return u.store.EachIncompleteOFF(ctx, emit)
}

// FixField lets the author set one field of an OFF product by hand.
type FixField struct {
	store  SyncStore
	locker Locker
	clock  clock.Clock
}

// NewFixField returns the use case writing to store under locker and stamping rows from clk.
func NewFixField(store SyncStore, locker Locker, clk clock.Clock) *FixField {
	return &FixField{store: store, locker: locker, clock: clk}
}

// Execute sets field of the OFF product with that barcode from text and records the field in
// manual_fields, so a later sync keeps it. The product becomes visible once it has a name and kcal.
// Errors: ErrLocked; domain.ErrNotFound for an unknown barcode; *domain.ErrUnfixableField for the
// barcode; *domain.ValidationError for a value that is not valid for the field (FR-008).
func (u *FixField) Execute(ctx context.Context, barcode string, field domain.Field, value string) error {
	unlock, acquired, err := u.locker.TryLock(ctx)
	if err != nil {
		return err
	}
	if !acquired {
		return ErrLocked
	}
	defer unlock()

	stored, err := u.store.OFFByBarcodes(ctx, []string{barcode})
	if err != nil {
		return err
	}
	p, ok := stored[barcode]
	if !ok {
		return domain.ErrNotFound
	}
	fixed, err := domain.ApplyFix(p.Fields, field, value)
	if err != nil {
		return err
	}
	p.Fields = fixed
	p.ManualFields = domain.WithManualField(p.ManualFields, field)
	p.UpdatedAt = u.clock.Now().UTC()
	if p.Fields.Complete() {
		p.DeletedAt = nil
	}
	return u.store.SaveOFF(ctx, []domain.Product{p})
}
