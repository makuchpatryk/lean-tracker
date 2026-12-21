// Package infrastructure holds the only SQL of the diary module: the sync store of diary entries.
package infrastructure

import (
	"context"
	"encoding/json"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"

	"example.com/lean-tracker/apps/api/internal/diary/internal/domain"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// EntriesStore stores diary entries for sync. It holds no state: every call runs on the Querier of the
// transaction or snapshot sync opened. The JSON of a record is the contract's SyncEntry.
type EntriesStore struct{}

// NewEntriesStore returns the store.
func NewEntriesStore() *EntriesStore { return &EntriesStore{} }

var (
	_ sync.Store        = (*EntriesStore)(nil)
	_ sync.EntryHistory = (*EntriesStore)(nil)
	_ sync.Counter      = (*EntriesStore)(nil)
)

// Collection implements sync.Store.
func (*EntriesStore) Collection() sync.Collection { return sync.Entries }

// entryColumns lists the columns of every entry select, in the order scanEntry reads them.
const entryColumns = `id::text, entry_date, meal, product_name, source, source_ref, base_unit,
  kcal_per_100::float8, protein_per_100::float8, fat_per_100::float8, carbs_per_100::float8,
  quantity::float8, unit, serving_size::float8, updated_at, deleted_at`

// Decode implements sync.Store: it parses a SyncEntry and validates it (BR-003, BR-005, BR-006). A
// refused entry comes back as a *sync.Rejection, with its key when the id could be read.
func (*EntriesStore) Decode(payload json.RawMessage) (sync.Record, error) {
	var wire openapi.SyncEntry
	if err := json.Unmarshal(payload, &wire); err != nil {
		return sync.Record{}, sync.Reject(sync.CodeValidation, "entry is not valid JSON of the contract")
	}
	entry, dateErr := fromWire(wire)
	rec := sync.Record{Key: entry.ID, UpdatedAt: entry.UpdatedAt, DeletedAt: entry.DeletedAt, Payload: payload}
	if entry.ID == uuid.Nil.String() {
		rec.Key = ""
	}
	if dateErr != nil {
		return rec, sync.Reject(sync.CodeValidation, "entry_date must be yyyy-MM-dd")
	}
	if err := domain.Validate(entry); err != nil {
		return rec, sync.Reject(sync.CodeValidation, err.Error())
	}
	if rec.Key == "" {
		return rec, sync.Reject(sync.CodeValidation, "id is required")
	}
	return rec, nil
}

// Stored implements sync.Store.
func (*EntriesStore) Stored(ctx context.Context, q sync.Querier, userID string, keys []string) (map[string]sync.Record, error) {
	rows, err := q.Query(ctx, `select `+entryColumns+` from public.diary_entries
where user_id = $1 and id = any($2::uuid[])`, userID, keys)
	if err != nil {
		return nil, fmt.Errorf("diary: read stored entries: %w", err)
	}
	defer rows.Close()
	out := make(map[string]sync.Record, len(keys))
	for rows.Next() {
		rec, _, err := scanEntry(rows)
		if err != nil {
			return nil, err
		}
		out[rec.Key] = rec
	}
	return out, rows.Err()
}

// Count implements sync.Counter: the entries of the user, deleted rows included (SEC1).
func (*EntriesStore) Count(ctx context.Context, q sync.Querier, userID string) (int, error) {
	var n int
	if err := q.QueryRow(ctx, `select count(*) from public.diary_entries where user_id = $1`, userID).Scan(&n); err != nil {
		return 0, fmt.Errorf("diary: count entries: %w", err)
	}
	return n, nil
}

// Put implements sync.Store. The conflict clause only updates a row of the same user; when the id
// belongs to another user nothing is written and the record is refused as FORBIDDEN (BR-001).
func (*EntriesStore) Put(ctx context.Context, q sync.Querier, userID string, rec sync.Record) error {
	var wire openapi.SyncEntry
	if err := json.Unmarshal(rec.Payload, &wire); err != nil {
		return fmt.Errorf("diary: put entry: %w", err)
	}
	e, err := fromWire(wire)
	if err != nil {
		return fmt.Errorf("diary: put entry: %w", err)
	}
	changed, err := q.Exec(ctx, `insert into public.diary_entries
  (id, user_id, entry_date, meal, product_name, source, source_ref, base_unit,
   kcal_per_100, protein_per_100, fat_per_100, carbs_per_100,
   quantity, unit, serving_size, updated_at, deleted_at, server_seq)
values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, nextval('public.sync_seq'))
on conflict (id) do update set
  entry_date = excluded.entry_date, meal = excluded.meal, product_name = excluded.product_name,
  source = excluded.source, source_ref = excluded.source_ref, base_unit = excluded.base_unit,
  kcal_per_100 = excluded.kcal_per_100, protein_per_100 = excluded.protein_per_100,
  fat_per_100 = excluded.fat_per_100, carbs_per_100 = excluded.carbs_per_100,
  quantity = excluded.quantity, unit = excluded.unit, serving_size = excluded.serving_size,
  updated_at = excluded.updated_at, deleted_at = excluded.deleted_at, server_seq = excluded.server_seq
where public.diary_entries.user_id = excluded.user_id`,
		e.ID, userID, e.Date, string(e.Meal), e.ProductName, string(e.Source), nullable(e.SourceRef), string(e.BaseUnit),
		e.Kcal, e.Protein, e.Fat, e.Carbs, e.Quantity, e.Unit, e.ServingSize, rec.UpdatedAt, rec.DeletedAt)
	if err != nil {
		return fmt.Errorf("diary: put entry: %w", err)
	}
	if changed == 0 {
		return sync.Reject(sync.CodeForbidden, "entry id belongs to another user")
	}
	return nil
}

// Changes implements sync.Store: entries of userID written after afterSeq, oldest write first.
// entriesFrom keeps only entries dated on or after it (the first pull of a new device).
func (*EntriesStore) Changes(ctx context.Context, q sync.Querier, userID string, afterSeq int64, limit int, entriesFrom *time.Time) ([]sync.Change, error) {
	rows, err := q.Query(ctx, `select `+entryColumns+`, server_seq from public.diary_entries
where user_id = $1 and server_seq > $2 and ($4::date is null or entry_date >= $4::date)
order by server_seq
limit $3`, userID, afterSeq, limit, entriesFrom)
	if err != nil {
		return nil, fmt.Errorf("diary: read entry changes: %w", err)
	}
	defer rows.Close()
	var out []sync.Change
	for rows.Next() {
		var seq int64
		rec, _, err := scanEntry(rows, &seq)
		if err != nil {
			return nil, err
		}
		out = append(out, sync.Change{Seq: seq, Record: rec})
	}
	return out, rows.Err()
}

// EntriesInRange implements sync.EntryHistory: entries dated from..to, newest first, by keyset
// (entry_date, id). Deleted entries are included as tombstones.
func (*EntriesStore) EntriesInRange(ctx context.Context, q sync.Querier, userID string, from, to time.Time, after string, limit int) (sync.EntryPage, error) {
	var afterDate *time.Time
	var afterID *string
	if after != "" {
		date, id, err := parseKeyset(after)
		if err != nil {
			return sync.EntryPage{}, err
		}
		afterDate, afterID = &date, &id
	}
	rows, err := q.Query(ctx, `select `+entryColumns+` from public.diary_entries
where user_id = $1 and entry_date between $2::date and $3::date
  and ($4::date is null or (entry_date, id) < ($4::date, $5::uuid))
order by entry_date desc, id desc
limit $6`, userID, from, to, afterDate, afterID, limit+1)
	if err != nil {
		return sync.EntryPage{}, fmt.Errorf("diary: read entries of range: %w", err)
	}
	defer rows.Close()
	var items []sync.Record
	var dates []time.Time
	for rows.Next() {
		rec, date, err := scanEntry(rows)
		if err != nil {
			return sync.EntryPage{}, err
		}
		items, dates = append(items, rec), append(dates, date)
	}
	if err := rows.Err(); err != nil {
		return sync.EntryPage{}, err
	}
	page := sync.EntryPage{Items: items}
	if len(items) > limit {
		last := limit - 1
		page.Items = items[:limit]
		page.NextAfter = keyset(dates[last], items[last].Key)
	}
	older, err := hasOlder(ctx, q, userID, from)
	if err != nil {
		return sync.EntryPage{}, err
	}
	page.HasOlder = older
	return page, nil
}

func hasOlder(ctx context.Context, q sync.Querier, userID string, before time.Time) (bool, error) {
	var older bool
	err := q.QueryRow(ctx, `select exists (select 1 from public.diary_entries where user_id = $1 and entry_date < $2::date)`,
		userID, before).Scan(&older)
	if err != nil {
		return false, fmt.Errorf("diary: check older entries: %w", err)
	}
	return older, nil
}

// keyset formats the position after an entry: its date and id, which the next page continues from.
func keyset(date time.Time, id string) string { return date.Format(time.DateOnly) + "|" + id }

func parseKeyset(s string) (time.Time, string, error) {
	datePart, id, ok := strings.Cut(s, "|")
	if !ok {
		return time.Time{}, "", sync.ErrInvalidRequest
	}
	date, err := time.Parse(time.DateOnly, datePart)
	if err != nil {
		return time.Time{}, "", sync.ErrInvalidRequest
	}
	if _, err := uuid.Parse(id); err != nil {
		return time.Time{}, "", sync.ErrInvalidRequest
	}
	return date, id, nil
}

// scanEntry reads one entryColumns row, then the extra destinations (the server_seq of Changes), and
// returns the record with the contract JSON as payload and the entry date for the keyset.
func scanEntry(rows sync.Rows, extra ...any) (sync.Record, time.Time, error) {
	var (
		wire                       openapi.SyncEntry
		id, meal, source, baseUnit string
		date                       time.Time
	)
	dest := append([]any{&id, &date, &meal, &wire.ProductName, &source, &wire.SourceRef, &baseUnit,
		&wire.KcalPer100, &wire.ProteinPer100, &wire.FatPer100, &wire.CarbsPer100,
		&wire.Quantity, &wire.Unit, &wire.ServingSize, &wire.UpdatedAt, &wire.DeletedAt}, extra...)
	if err := rows.Scan(dest...); err != nil {
		return sync.Record{}, time.Time{}, fmt.Errorf("diary: scan entry: %w", err)
	}
	parsed, err := uuid.Parse(id)
	if err != nil {
		return sync.Record{}, time.Time{}, fmt.Errorf("diary: scan entry: %w", err)
	}
	wire.Id = parsed
	wire.EntryDate = date.Format(time.DateOnly)
	wire.Meal, wire.Source, wire.BaseUnit = meal, openapi.SyncEntrySource(source), openapi.BaseUnit(baseUnit)
	wire.UpdatedAt = wire.UpdatedAt.UTC()
	wire.DeletedAt = utcPtr(wire.DeletedAt)
	payload, err := json.Marshal(wire)
	if err != nil {
		return sync.Record{}, time.Time{}, fmt.Errorf("diary: encode entry: %w", err)
	}
	return sync.Record{Key: id, UpdatedAt: wire.UpdatedAt, DeletedAt: wire.DeletedAt, Payload: payload}, date, nil
}

// fromWire maps a SyncEntry to the domain entry. An entry_date that is not yyyy-MM-dd is an error;
// the entry then carries a zero date and the caller refuses it.
func fromWire(w openapi.SyncEntry) (domain.Entry, error) {
	date, dateErr := time.Parse(time.DateOnly, w.EntryDate)
	e := domain.Entry{
		ID: w.Id.String(), Date: date, Meal: domain.Meal(w.Meal),
		ProductName: w.ProductName, Source: domain.Source(w.Source), BaseUnit: domain.BaseUnit(w.BaseUnit),
		Kcal: w.KcalPer100, Protein: w.ProteinPer100, Fat: w.FatPer100, Carbs: w.CarbsPer100,
		Quantity: w.Quantity, Unit: w.Unit, ServingSize: w.ServingSize,
		UpdatedAt: w.UpdatedAt.UTC(), DeletedAt: utcPtr(w.DeletedAt),
	}
	if w.SourceRef != nil {
		e.SourceRef = *w.SourceRef
	}
	return e, dateErr
}

func utcPtr(t *time.Time) *time.Time {
	if t == nil {
		return nil
	}
	u := t.UTC()
	return &u
}

// nullable maps an empty string to SQL null.
func nullable(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}
