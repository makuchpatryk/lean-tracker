// Package infrastructure holds the only SQL of the settings module: the sync store of the goals.
package infrastructure

import (
	"context"
	"encoding/json"
	"fmt"
	"time"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/settings/internal/domain"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// GoalsStore stores the goals of a user for sync (BR-003, FR-013). There is one record per user, with
// the constant key sync.SettingsKey; the user always comes from the token, never from the record. It
// holds no state: every call runs on the Querier of the transaction or snapshot sync opened. The JSON
// of a record is the contract's SyncSettings. Goals have no tombstone.
type GoalsStore struct{}

// NewGoalsStore returns the store.
func NewGoalsStore() *GoalsStore { return &GoalsStore{} }

var _ sync.Store = (*GoalsStore)(nil)

// Collection implements sync.Store.
func (*GoalsStore) Collection() sync.Collection { return sync.Settings }

const goalColumns = `goal_kcal, goal_protein_g, goal_fat_g, goal_carbs_g, updated_at`

// Decode implements sync.Store: it parses SyncSettings and validates the four goals (BR-003).
func (*GoalsStore) Decode(payload json.RawMessage) (sync.Record, error) {
	var wire openapi.SyncSettings
	if err := json.Unmarshal(payload, &wire); err != nil {
		return sync.Record{}, sync.Reject(sync.CodeValidation, "settings are not valid JSON of the contract")
	}
	rec := sync.Record{Key: sync.SettingsKey, UpdatedAt: wire.UpdatedAt.UTC(), Payload: payload}
	if wire.UpdatedAt.IsZero() {
		return rec, sync.Reject(sync.CodeValidation, "updated_at is required")
	}
	if _, err := domain.NewGoals(wire.GoalKcal, wire.GoalProteinG, wire.GoalFatG, wire.GoalCarbsG); err != nil {
		return rec, sync.Reject(sync.CodeValidation, err.Error())
	}
	return rec, nil
}

// Stored implements sync.Store: the user's goals under the settings key, when saved.
func (*GoalsStore) Stored(ctx context.Context, q sync.Querier, userID string, keys []string) (map[string]sync.Record, error) {
	out := map[string]sync.Record{}
	if !contains(keys, sync.SettingsKey) {
		return out, nil
	}
	rec, found, err := readGoals(ctx, q, userID, `select `+goalColumns+` from public.user_settings where user_id = $1`, nil)
	if err != nil || !found {
		return out, err
	}
	out[sync.SettingsKey] = rec.Record
	return out, nil
}

// Put implements sync.Store. The conflict target is user_id, so a call for one user can never change
// another user's row (BR-001).
func (*GoalsStore) Put(ctx context.Context, q sync.Querier, userID string, rec sync.Record) error {
	var wire openapi.SyncSettings
	if err := json.Unmarshal(rec.Payload, &wire); err != nil {
		return fmt.Errorf("settings: put goals: %w", err)
	}
	_, err := q.Exec(ctx, `insert into public.user_settings
  (user_id, goal_kcal, goal_protein_g, goal_fat_g, goal_carbs_g, updated_at, server_seq)
values ($1::uuid, $2, $3, $4, $5, $6, nextval('public.sync_seq'))
on conflict (user_id) do update set
  goal_kcal = excluded.goal_kcal, goal_protein_g = excluded.goal_protein_g,
  goal_fat_g = excluded.goal_fat_g, goal_carbs_g = excluded.goal_carbs_g,
  updated_at = excluded.updated_at, server_seq = excluded.server_seq`,
		userID, wire.GoalKcal, wire.GoalProteinG, wire.GoalFatG, wire.GoalCarbsG, rec.UpdatedAt)
	if err != nil {
		return fmt.Errorf("settings: put goals: %w", err)
	}
	return nil
}

// Changes implements sync.Store: the goals when written after afterSeq.
func (*GoalsStore) Changes(ctx context.Context, q sync.Querier, userID string, afterSeq int64, _ int, _ *time.Time) ([]sync.Change, error) {
	change, found, err := readGoals(ctx, q, userID, `select `+goalColumns+`, server_seq from public.user_settings
where user_id = $1 and server_seq > $2`, &afterSeq)
	if err != nil || !found {
		return nil, err
	}
	return []sync.Change{change}, nil
}

// readGoals runs a one-row select of the goal columns (and the sequence when afterSeq is given).
func readGoals(ctx context.Context, q sync.Querier, userID, sql string, afterSeq *int64) (sync.Change, bool, error) {
	var (
		wire openapi.SyncSettings
		seq  int64
	)
	dest := []any{&wire.GoalKcal, &wire.GoalProteinG, &wire.GoalFatG, &wire.GoalCarbsG, &wire.UpdatedAt}
	args := []any{userID}
	if afterSeq != nil {
		dest, args = append(dest, &seq), append(args, *afterSeq)
	}
	rows, err := q.Query(ctx, sql, args...)
	if err != nil {
		return sync.Change{}, false, fmt.Errorf("settings: read goals: %w", err)
	}
	defer rows.Close()
	if !rows.Next() {
		return sync.Change{}, false, rows.Err()
	}
	if err := rows.Scan(dest...); err != nil {
		return sync.Change{}, false, fmt.Errorf("settings: scan goals: %w", err)
	}
	wire.UpdatedAt = wire.UpdatedAt.UTC()
	payload, err := json.Marshal(wire)
	if err != nil {
		return sync.Change{}, false, fmt.Errorf("settings: encode goals: %w", err)
	}
	return sync.Change{Seq: seq, Record: sync.Record{Key: sync.SettingsKey, UpdatedAt: wire.UpdatedAt, Payload: payload}}, true, nil
}

func contains(keys []string, key string) bool {
	for _, k := range keys {
		if k == key {
			return true
		}
	}
	return false
}
