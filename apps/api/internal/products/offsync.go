package products

import (
	"context"

	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/kernel/clock"
	"example.com/lean-tracker/apps/api/internal/products/internal/application"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
	"example.com/lean-tracker/apps/api/internal/products/internal/infrastructure"
)

// SyncReport counts what one sync did.
type SyncReport = application.SyncReport

// Errors offsync tells apart; anything else is an unexpected failure.
var (
	// ErrLocked means another offsync run holds the lock.
	ErrLocked = application.ErrLocked
	// ErrEmptyDump means the dump held no usable record.
	ErrEmptyDump = application.ErrEmptyDump
	// ErrProductNotFound means no OFF product has that barcode.
	ErrProductNotFound = domain.ErrNotFound
)

// Gap is an OFF product that lacks a name or kcal and stays hidden until fixed.
type Gap struct {
	Barcode string
	Name    string
	Brand   string
	Missing []string // the missing fields, named as offsync --fix takes them
}

// FixableFields are the product fields offsync --fix can set, named as in the contract.
func FixableFields() []string {
	return []string{
		string(domain.FieldName), string(domain.FieldBrand), string(domain.FieldBaseUnit),
		string(domain.FieldKcal), string(domain.FieldProtein), string(domain.FieldFat),
		string(domain.FieldCarbs), string(domain.FieldServingSize),
	}
}

// Offsync is the Open Food Facts import toolkit behind cmd/offsync: sync, gaps report and fix. Every
// operation takes the same database lock, so two runs never overlap.
type Offsync struct {
	store  *infrastructure.Repository
	locker *infrastructure.Locker
	clock  clock.Clock
}

// NewOffsync builds the toolkit on pool. Like New, it builds its adapters here because Go's internal/
// rule hides them from cmd/offsync, which stays the composition root (ARCHITECTURE AD11).
func NewOffsync(pool *pgxpool.Pool, clk clock.Clock) *Offsync {
	return &Offsync{store: infrastructure.NewRepository(pool), locker: infrastructure.NewLocker(pool), clock: clk}
}

// Sync imports the JSONL dump at dumpPath (plain or .gz). A non-empty country (an OFF country name such as
// "poland") limits the import to products listing it. See application.SyncOFF.
func (o *Offsync) Sync(ctx context.Context, dumpPath, country string) (SyncReport, error) {
	sync := application.NewSyncOFF(infrastructure.NewDumpFile(dumpPath), o.store, o.locker, o.clock)
	sync.Country = country
	return sync.Execute(ctx)
}

// Report calls emit for every OFF product without a name or kcal.
func (o *Offsync) Report(ctx context.Context, emit func(Gap) error) error {
	return application.NewGapsReport(o.store, o.locker).Execute(ctx, func(p domain.Product) error {
		gap := Gap{Barcode: p.Fields.Barcode, Name: p.Fields.Name, Brand: p.Fields.Brand}
		for _, field := range p.Fields.Missing() {
			gap.Missing = append(gap.Missing, string(field))
		}
		return emit(gap)
	})
}

// Fix sets one field of the OFF product with that barcode and protects it from later syncs. field is
// one of FixableFields; an unknown name or an invalid value returns an error that says so.
func (o *Offsync) Fix(ctx context.Context, barcode, field, value string) error {
	parsed, ok := domain.ParseField(field)
	if !ok {
		return &domain.ValidationError{Field: domain.Field(field), Reason: "is not a product field"}
	}
	return application.NewFixField(o.store, o.locker, o.clock).Execute(ctx, barcode, parsed, value)
}
