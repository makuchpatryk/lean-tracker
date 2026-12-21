package infrastructure

import (
	"context"
	"encoding/json"
	"fmt"
	"strings"
	"time"

	"example.com/lean-tracker/apps/api/internal/diary/internal/domain"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// MealsStore stores the meals of a user for sync (BR-005, FR-013). It holds no state: every call runs on
// the Querier of the transaction or snapshot sync opened. The JSON of a record is the contract's SyncMeal.
// A meal is identified by (user_id, id) and the user always comes from the token, never from the record.
type MealsStore struct{}

// NewMealsStore returns the store.
func NewMealsStore() *MealsStore { return &MealsStore{} }

var _ sync.Store = (*MealsStore)(nil)
var _ sync.Counter = (*MealsStore)(nil)

// Collection implements sync.Store.
func (*MealsStore) Collection() sync.Collection { return sync.Meals }

const mealColumns = `id, name, position, updated_at, deleted_at`

// Decode implements sync.Store: it parses a SyncMeal and validates it. A refused meal comes back as a
// *sync.Rejection, with its key when the id could be read.
func (*MealsStore) Decode(payload json.RawMessage) (sync.Record, error) {
	var wire openapi.SyncMeal
	if err := json.Unmarshal(payload, &wire); err != nil {
		return sync.Record{}, sync.Reject(sync.CodeValidation, "meal is not valid JSON of the contract")
	}
	meal := fromMealWire(wire)
	rec := sync.Record{Key: meal.ID, UpdatedAt: meal.UpdatedAt, DeletedAt: meal.DeletedAt, Payload: payload}
	if err := domain.ValidateMeal(meal); err != nil {
		return rec, sync.Reject(sync.CodeValidation, err.Error())
	}
	return rec, nil
}

// Stored implements sync.Store.
func (*MealsStore) Stored(ctx context.Context, q sync.Querier, userID string, keys []string) (map[string]sync.Record, error) {
	rows, err := q.Query(ctx, `select `+mealColumns+` from public.meals
where user_id = $1 and id = any($2::text[])`, userID, keys)
	if err != nil {
		return nil, fmt.Errorf("diary: read stored meals: %w", err)
	}
	defer rows.Close()
	out := make(map[string]sync.Record, len(keys))
	for rows.Next() {
		rec, err := scanMeal(rows)
		if err != nil {
			return nil, err
		}
		out[rec.Key] = rec
	}
	return out, rows.Err()
}

// Count implements sync.Counter: the meals of the user, deleted rows included (SEC1).
func (*MealsStore) Count(ctx context.Context, q sync.Querier, userID string) (int, error) {
	var n int
	if err := q.QueryRow(ctx, `select count(*) from public.meals where user_id = $1`, userID).Scan(&n); err != nil {
		return 0, fmt.Errorf("diary: count meals: %w", err)
	}
	return n, nil
}

// Put implements sync.Store. The primary key includes the user, so a call for one user can never change
// another user's meal (BR-001).
func (*MealsStore) Put(ctx context.Context, q sync.Querier, userID string, rec sync.Record) error {
	var wire openapi.SyncMeal
	if err := json.Unmarshal(rec.Payload, &wire); err != nil {
		return fmt.Errorf("diary: put meal: %w", err)
	}
	m := fromMealWire(wire)
	_, err := q.Exec(ctx, `insert into public.meals (user_id, id, name, position, updated_at, deleted_at, server_seq)
values ($1::uuid, $2, $3, $4, $5, $6, nextval('public.sync_seq'))
on conflict (user_id, id) do update set
  name = excluded.name, position = excluded.position, updated_at = excluded.updated_at,
  deleted_at = excluded.deleted_at, server_seq = excluded.server_seq`,
		userID, m.ID, m.Name, m.Position, rec.UpdatedAt, rec.DeletedAt)
	if err != nil {
		return fmt.Errorf("diary: put meal: %w", err)
	}
	return nil
}

// Changes implements sync.Store: meals of userID written after afterSeq, oldest write first.
func (*MealsStore) Changes(ctx context.Context, q sync.Querier, userID string, afterSeq int64, limit int, _ *time.Time) ([]sync.Change, error) {
	rows, err := q.Query(ctx, `select `+mealColumns+`, server_seq from public.meals
where user_id = $1 and server_seq > $2
order by server_seq
limit $3`, userID, afterSeq, limit)
	if err != nil {
		return nil, fmt.Errorf("diary: read meal changes: %w", err)
	}
	defer rows.Close()
	var out []sync.Change
	for rows.Next() {
		var seq int64
		rec, err := scanMeal(rows, &seq)
		if err != nil {
			return nil, err
		}
		out = append(out, sync.Change{Seq: seq, Record: rec})
	}
	return out, rows.Err()
}

// scanMeal reads one mealColumns row, then the extra destinations (the server_seq of Changes), and
// returns the record with the contract JSON as payload.
func scanMeal(rows sync.Rows, extra ...any) (sync.Record, error) {
	var wire openapi.SyncMeal
	dest := append([]any{&wire.Id, &wire.Name, &wire.Position, &wire.UpdatedAt, &wire.DeletedAt}, extra...)
	if err := rows.Scan(dest...); err != nil {
		return sync.Record{}, fmt.Errorf("diary: scan meal: %w", err)
	}
	wire.UpdatedAt = wire.UpdatedAt.UTC()
	wire.DeletedAt = utcPtr(wire.DeletedAt)
	payload, err := json.Marshal(wire)
	if err != nil {
		return sync.Record{}, fmt.Errorf("diary: encode meal: %w", err)
	}
	return sync.Record{Key: wire.Id, UpdatedAt: wire.UpdatedAt, DeletedAt: wire.DeletedAt, Payload: payload}, nil
}

// fromMealWire maps a SyncMeal to the domain meal. The name is trimmed, as the database check measures it.
func fromMealWire(w openapi.SyncMeal) domain.MealRecord {
	m := domain.MealRecord{ID: w.Id, Position: w.Position, UpdatedAt: w.UpdatedAt.UTC(), DeletedAt: utcPtr(w.DeletedAt)}
	if w.Name != nil {
		name := strings.TrimSpace(*w.Name)
		m.Name = &name
	}
	return m
}
