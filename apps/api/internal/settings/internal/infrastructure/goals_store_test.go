package infrastructure_test

import (
	"context"
	"encoding/json"
	"errors"
	"os"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/settings/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// openDB connects to the local Postgres named by TEST_DATABASE_URL (make db-reset first). The test is
// skipped when the variable is unset, so CI and a plain `make test` stay database-free.
func openDB(t *testing.T) *pgxpool.Pool {
	t.Helper()
	url := os.Getenv("TEST_DATABASE_URL")
	if url == "" {
		t.Skip("TEST_DATABASE_URL not set")
	}
	pool, err := pgxpool.New(context.Background(), url)
	if err != nil {
		t.Fatalf("open pool: %v", err)
	}
	t.Cleanup(pool.Close)
	return pool
}

func newUser(t *testing.T, pool *pgxpool.Pool) string {
	t.Helper()
	var id string
	if err := pool.QueryRow(context.Background(), `insert into auth.users (id) values (gen_random_uuid()) returning id::text`).Scan(&id); err != nil {
		t.Fatalf("insert auth user: %v", err)
	}
	t.Cleanup(func() { _, _ = pool.Exec(context.Background(), `delete from auth.users where id = $1`, id) })
	return id
}

var at = time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)

func goalsJSON(kcal int, updated time.Time) json.RawMessage {
	b, _ := json.Marshal(map[string]any{
		"goal_kcal": kcal, "goal_protein_g": 100, "goal_fat_g": 60, "goal_carbs_g": 250,
		"updated_at": updated.Format(time.RFC3339Nano),
	})
	return b
}

func put(t *testing.T, pool *pgxpool.Pool, store *infrastructure.GoalsStore, user string, payload json.RawMessage) {
	t.Helper()
	rec, err := store.Decode(payload)
	if err != nil {
		t.Fatalf("decode: %v", err)
	}
	if err := store.Put(context.Background(), sync.NewQuerier(pool), user, rec); err != nil {
		t.Fatalf("put: %v", err)
	}
}

func TestDecodeAcceptsGoalsAndKeysThemBySettingsKey(t *testing.T) {
	rec, err := infrastructure.NewGoalsStore().Decode(goalsJSON(2000, at))

	if err != nil || rec.Key != sync.SettingsKey || !rec.UpdatedAt.Equal(at) || rec.DeletedAt != nil {
		t.Fatalf("got %+v %v", rec, err)
	}
}

func TestDecodeRefusesGoalsOutsideTheRanges(t *testing.T) {
	// BR-003: kcal is 500..10000.
	for _, kcal := range []int{499, 10001} {
		_, err := infrastructure.NewGoalsStore().Decode(goalsJSON(kcal, at))
		var rej *sync.Rejection
		if !errors.As(err, &rej) || rej.Code != sync.CodeValidation {
			t.Errorf("kcal %d: got %v; want VALIDATION_ERROR", kcal, err)
		}
	}
}

func TestDecodeRefusesBrokenJSONAndMissingTimestamp(t *testing.T) {
	for _, payload := range []string{`[`, `{"goal_kcal":2000,"goal_protein_g":1,"goal_fat_g":1,"goal_carbs_g":1}`} {
		_, err := infrastructure.NewGoalsStore().Decode(json.RawMessage(payload))
		var rej *sync.Rejection
		if !errors.As(err, &rej) {
			t.Errorf("%s: got %v; want a rejection", payload, err)
		}
	}
}

func TestPutThenStoredAndChangesReturnTheGoals(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewGoalsStore()
	user := newUser(t, pool)
	q := sync.NewQuerier(pool)
	put(t, pool, store, user, goalsJSON(2000, at))

	stored, err := store.Stored(ctx, q, user, []string{sync.SettingsKey})
	changes, err2 := store.Changes(ctx, q, user, 0, 10, nil)

	if err != nil || err2 != nil || len(stored) != 1 || len(changes) != 1 || !stored[sync.SettingsKey].UpdatedAt.Equal(at) {
		t.Fatalf("stored %v %v; changes %v %v", stored, err, changes, err2)
	}
	var wire map[string]any
	_ = json.Unmarshal(changes[0].Record.Payload, &wire)
	if wire["goal_kcal"] != 2000.0 {
		t.Fatalf("payload = %v", wire)
	}
}

func TestPutBumpsServerSeqAndChangesSkipsAlreadySeenGoals(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewGoalsStore()
	user := newUser(t, pool)
	q := sync.NewQuerier(pool)
	put(t, pool, store, user, goalsJSON(2000, at))
	first, _ := store.Changes(ctx, q, user, 0, 10, nil)

	if after, _ := store.Changes(ctx, q, user, first[0].Seq, 10, nil); len(after) != 0 {
		t.Fatalf("changes after the cursor: %v", after)
	}
	put(t, pool, store, user, goalsJSON(2500, at.Add(time.Minute)))
	second, _ := store.Changes(ctx, q, user, first[0].Seq, 10, nil)

	if len(second) != 1 || second[0].Seq <= first[0].Seq {
		t.Fatalf("server_seq did not grow: %v then %v", first, second)
	}
}

func TestStoredIgnoresOtherKeysAndOtherUsers(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewGoalsStore()
	a, b := newUser(t, pool), newUser(t, pool)
	put(t, pool, store, a, goalsJSON(2000, at))
	q := sync.NewQuerier(pool)

	if got, err := store.Stored(ctx, q, b, []string{sync.SettingsKey}); err != nil || len(got) != 0 {
		t.Fatalf("B reads A: %v %v", got, err)
	}
	if got, err := store.Stored(ctx, q, a, []string{"other"}); err != nil || len(got) != 0 {
		t.Fatalf("other key: %v %v", got, err)
	}
	if got, err := store.Changes(ctx, q, b, 0, 10, nil); err != nil || len(got) != 0 {
		t.Fatalf("B changes: %v %v", got, err)
	}
}
