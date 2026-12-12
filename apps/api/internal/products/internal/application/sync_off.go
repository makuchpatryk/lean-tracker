package application

import (
	"context"
	"time"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

// DefaultBatchSize is how many OFF records SyncOFF saves per transaction.
const DefaultBatchSize = 1000

// SyncReport counts what one SyncOFF run did.
type SyncReport struct {
	Records    int // usable records read from the dump
	Skipped    int // records without a usable barcode
	Incomplete int // records saved hidden because they lack a name or kcal
	Hidden     int // stored OFF products no longer in the dump, now hidden
}

// SyncOFF imports an Open Food Facts dump into the products table (FR-007).
type SyncOFF struct {
	source OFFSource
	store  SyncStore
	locker Locker
	clock  clock.Clock
	// BatchSize is how many records go into one transaction; NewSyncOFF sets DefaultBatchSize.
	BatchSize int
	// Country limits the import to records listing that country (an OFF country name such as "poland"); empty
	// imports everything. Products outside it are not read into the table, so a sync with a country hides the stored
	// OFF products of other countries like any product gone from the dump.
	Country string
}

// NewSyncOFF returns the use case reading source and writing to store under locker.
func NewSyncOFF(source OFFSource, store SyncStore, locker Locker, clk clock.Clock) *SyncOFF {
	return &SyncOFF{source: source, store: store, locker: locker, clock: clk, BatchSize: DefaultBatchSize}
}

// Execute runs one full sync. It returns ErrLocked at once when another offsync run holds the lock.
//
// Every record is mapped (FR-007) and merged with the stored row field by field, so fields in
// manual_fields keep the author's value. A record without name or kcal is saved hidden and shows up in
// the gaps report. Every saved row is stamped with the start time of the run; when the dump has been
// read to the end, stored OFF products with an older stamp are gone from OFF and become hidden.
// A failed run hides nothing and is simply run again: the upsert is idempotent.
func (u *SyncOFF) Execute(ctx context.Context) (SyncReport, error) {
	unlock, acquired, err := u.locker.TryLock(ctx)
	if err != nil {
		return SyncReport{}, err
	}
	if !acquired {
		return SyncReport{}, ErrLocked
	}
	defer unlock()

	started := u.clock.Now().UTC()
	country := domain.CountryTag(u.Country)
	var report SyncReport
	batch := newBatch()
	flush := func() error {
		if batch.len() == 0 {
			return nil
		}
		defer batch.reset()
		return u.save(ctx, batch, started, &report)
	}
	err = u.source.Each(ctx, func(r domain.OFFRecord) error {
		if country != "" && !r.InCountry(country) {
			return nil
		}
		fields, ok := domain.MapOFF(r)
		if !ok {
			report.Skipped++
			return nil
		}
		report.Records++
		batch.add(fields)
		if batch.len() >= u.BatchSize {
			return flush()
		}
		return nil
	})
	if err != nil {
		return report, err
	}
	if err := flush(); err != nil {
		return report, err
	}
	if report.Records == 0 {
		return report, ErrEmptyDump
	}
	hidden, err := u.store.HideUnseenOFF(ctx, started, started)
	if err != nil {
		return report, err
	}
	report.Hidden = hidden
	return report, nil
}

// save merges one batch with the stored rows and writes it.
func (u *SyncOFF) save(ctx context.Context, b *batch, started time.Time, report *SyncReport) error {
	stored, err := u.store.OFFByBarcodes(ctx, b.barcodes())
	if err != nil {
		return err
	}
	products := make([]domain.Product, 0, b.len())
	for _, incoming := range b.fields() {
		p := domain.Product{
			ID: domain.OFFID(incoming.Barcode), Source: domain.SourceOff,
			Fields: incoming, UpdatedAt: started,
		}
		if current, ok := stored[incoming.Barcode]; ok {
			p.ID = current.ID
			p.ManualFields = current.ManualFields
			p.Fields = domain.MergeOFF(current.Fields, incoming, current.ManualFields)
		}
		if !p.Fields.Complete() {
			p.DeletedAt = &started
			report.Incomplete++
		}
		products = append(products, p)
	}
	return u.store.SaveOFF(ctx, products)
}

// batch collects records for one transaction. A barcode that appears twice in a batch keeps its last
// record, because one statement cannot update a row twice.
type batch struct {
	order []string
	byKey map[string]domain.Fields
}

func newBatch() *batch { return &batch{byKey: map[string]domain.Fields{}} }

func (b *batch) add(f domain.Fields) {
	if _, seen := b.byKey[f.Barcode]; !seen {
		b.order = append(b.order, f.Barcode)
	}
	b.byKey[f.Barcode] = f
}

func (b *batch) len() int { return len(b.order) }

func (b *batch) barcodes() []string { return b.order }

func (b *batch) fields() []domain.Fields {
	out := make([]domain.Fields, 0, len(b.order))
	for _, code := range b.order {
		out = append(out, b.byKey[code])
	}
	return out
}

func (b *batch) reset() {
	b.order = nil
	b.byKey = map[string]domain.Fields{}
}
