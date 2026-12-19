package infrastructure_test

import (
	"context"
	"encoding/json"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/diary/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/platform/testdb"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// openDB connects to the local Postgres named by TEST_DATABASE_URL (make db-migrate first). The test is
// skipped when the variable is unset, so a plain `make test` stays database-free (see testdb.URL).
func openDB(t *testing.T) *pgxpool.Pool {
	t.Helper()
	url := testdb.URL(t)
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
	if err := pool.QueryRow(context.Background(), `insert into public.users (id) values (gen_random_uuid()) returning id::text`).Scan(&id); err != nil {
		t.Fatalf("insert user: %v", err)
	}
	t.Cleanup(func() { _, _ = pool.Exec(context.Background(), `delete from public.users where id = $1`, id) })
	return id
}

func newID(t *testing.T, pool *pgxpool.Pool) string {
	t.Helper()
	var id string
	if err := pool.QueryRow(context.Background(), `select gen_random_uuid()::text`).Scan(&id); err != nil {
		t.Fatalf("uuid: %v", err)
	}
	return id
}

var at = time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)

// entryJSON is a SyncEntry as a phone sends it.
func entryJSON(id, date string, updated time.Time, deleted *time.Time) json.RawMessage {
	m := map[string]any{
		"id": id, "entry_date": date, "meal": "lunch", "product_name": "Oats", "source": "off", "source_ref": "5900000000000",
		"base_unit": "g", "kcal_per_100": 370, "protein_per_100": 13, "fat_per_100": 7, "carbs_per_100": 60,
		"quantity": 80, "unit": "g", "updated_at": updated.Format(time.RFC3339Nano),
	}
	if deleted != nil {
		m["deleted_at"] = deleted.Format(time.RFC3339Nano)
	}
	b, _ := json.Marshal(m)
	return b
}

func put(t *testing.T, pool *pgxpool.Pool, store *infrastructure.EntriesStore, user string, payload json.RawMessage) error {
	t.Helper()
	rec, err := store.Decode(payload)
	if err != nil {
		t.Fatalf("decode: %v", err)
	}
	return store.Put(context.Background(), sync.NewQuerier(pool), user, rec)
}

func TestPutStoresEntryAndStoredReturnsContractJSON(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	user, id := newUser(t, pool), newID(t, pool)

	if err := put(t, pool, store, user, entryJSON(id, "2026-12-10", at, nil)); err != nil {
		t.Fatalf("put: %v", err)
	}

	got, err := store.Stored(ctx, sync.NewQuerier(pool), user, []string{id})
	if err != nil || len(got) != 1 {
		t.Fatalf("stored: %v %v", got, err)
	}
	var wire map[string]any
	if err := json.Unmarshal(got[id].Payload, &wire); err != nil {
		t.Fatal(err)
	}
	if wire["entry_date"] != "2026-12-10" || wire["quantity"] != 80.0 || wire["meal"] != "lunch" || !got[id].UpdatedAt.Equal(at) {
		t.Fatalf("unexpected stored entry: %v %v", wire, got[id].UpdatedAt)
	}
}

func TestPutBumpsServerSeqOnEveryWrite(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	user, id := newUser(t, pool), newID(t, pool)
	q := sync.NewQuerier(pool)

	if err := put(t, pool, store, user, entryJSON(id, "2026-12-10", at, nil)); err != nil {
		t.Fatal(err)
	}
	first, _ := store.Changes(ctx, q, user, 0, 10, nil)
	if err := put(t, pool, store, user, entryJSON(id, "2026-12-10", at.Add(time.Minute), nil)); err != nil {
		t.Fatal(err)
	}
	second, _ := store.Changes(ctx, q, user, 0, 10, nil)

	if len(first) != 1 || len(second) != 1 || second[0].Seq <= first[0].Seq {
		t.Fatalf("server_seq did not grow: %v then %v", first, second)
	}
	if after, _ := store.Changes(ctx, q, user, second[0].Seq, 10, nil); len(after) != 0 {
		t.Fatalf("changes after the cursor: %v", after)
	}
}

func TestPutRefusesIdOfAnotherUserAndLeavesTheRowAlone(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	owner, intruder, id := newUser(t, pool), newUser(t, pool), newID(t, pool)
	if err := put(t, pool, store, owner, entryJSON(id, "2026-12-10", at, nil)); err != nil {
		t.Fatal(err)
	}

	err := put(t, pool, store, intruder, entryJSON(id, "2026-12-11", at.Add(time.Hour), nil))

	var rej *sync.Rejection
	if !errorsAs(err, &rej) || rej.Code != sync.CodeForbidden {
		t.Fatalf("got %v; want FORBIDDEN", err)
	}
	got, _ := store.Stored(ctx, sync.NewQuerier(pool), owner, []string{id})
	if !got[id].UpdatedAt.Equal(at) {
		t.Fatalf("owner row changed: %v", got[id].UpdatedAt)
	}
	if other, _ := store.Stored(ctx, sync.NewQuerier(pool), intruder, []string{id}); len(other) != 0 {
		t.Fatalf("intruder sees the row: %v", other)
	}
}

func TestChangesWithEntriesFromKeepsOnlyRecentDays(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	user, oldID, newEntry := newUser(t, pool), newID(t, pool), newID(t, pool)
	if err := put(t, pool, store, user, entryJSON(oldID, "2026-11-01", at, nil)); err != nil {
		t.Fatal(err)
	}
	if err := put(t, pool, store, user, entryJSON(newEntry, "2026-12-09", at, nil)); err != nil {
		t.Fatal(err)
	}
	from := time.Date(2026, 12, 4, 0, 0, 0, 0, time.UTC)

	got, err := store.Changes(ctx, sync.NewQuerier(pool), user, 0, 10, &from)

	if err != nil || len(got) != 1 || got[0].Record.Key != newEntry {
		t.Fatalf("got %v %v; want only %s", got, err, newEntry)
	}
}

func TestChangesCarriesTombstones(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	user, id := newUser(t, pool), newID(t, pool)
	deleted := at
	if err := put(t, pool, store, user, entryJSON(id, "2026-12-10", at, &deleted)); err != nil {
		t.Fatal(err)
	}

	got, err := store.Changes(ctx, sync.NewQuerier(pool), user, 0, 10, nil)

	if err != nil || len(got) != 1 || got[0].Record.DeletedAt == nil {
		t.Fatalf("got %v %v; want one tombstone", got, err)
	}
}

func TestEntriesInRangePagesNewestFirstAndReportsOlder(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	user := newUser(t, pool)
	q := sync.NewQuerier(pool)
	ids := map[string]string{}
	for _, d := range []string{"2026-12-01", "2026-12-02", "2026-12-02", "2026-12-03", "2026-11-20"} {
		id := newID(t, pool)
		ids[id] = d
		if err := put(t, pool, store, user, entryJSON(id, d, at, nil)); err != nil {
			t.Fatal(err)
		}
	}
	from, to := time.Date(2026, 12, 1, 0, 0, 0, 0, time.UTC), time.Date(2026, 12, 3, 0, 0, 0, 0, time.UTC)

	first, err := store.EntriesInRange(ctx, q, user, from, to, "", 3)
	if err != nil || len(first.Items) != 3 || first.NextAfter == "" || !first.HasOlder {
		t.Fatalf("first page: %+v %v", first, err)
	}
	second, err := store.EntriesInRange(ctx, q, user, from, to, first.NextAfter, 3)

	if err != nil || len(second.Items) != 1 || second.NextAfter != "" {
		t.Fatalf("second page: %+v %v", second, err)
	}
	seen := map[string]bool{}
	for _, r := range append(first.Items, second.Items...) {
		if seen[r.Key] {
			t.Fatalf("entry %s on two pages", r.Key)
		}
		seen[r.Key] = true
	}
	if len(seen) != 4 {
		t.Fatalf("got %d entries; want the 4 inside the range", len(seen))
	}
}

func TestEntriesInRangeReportsNoOlderWhenRangeStartsAtTheFirstEntry(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	user := newUser(t, pool)
	if err := put(t, pool, store, user, entryJSON(newID(t, pool), "2026-12-01", at, nil)); err != nil {
		t.Fatal(err)
	}

	page, err := store.EntriesInRange(ctx, sync.NewQuerier(pool), user, time.Date(2026, 12, 1, 0, 0, 0, 0, time.UTC), time.Date(2026, 12, 5, 0, 0, 0, 0, time.UTC), "", 10)

	if err != nil || page.HasOlder || len(page.Items) != 1 {
		t.Fatalf("got %+v %v", page, err)
	}
}

func TestEntriesInRangeRejectsMalformedKeyset(t *testing.T) {
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	user := newUser(t, pool)
	from := time.Date(2026, 12, 1, 0, 0, 0, 0, time.UTC)

	_, err := store.EntriesInRange(context.Background(), sync.NewQuerier(pool), user, from, from, "garbage", 10)

	if !errorsIs(err, sync.ErrInvalidRequest) {
		t.Fatalf("got %v; want ErrInvalidRequest", err)
	}
}

func TestCountIncludesTombstonesAndNeverOtherUsersRows(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewEntriesStore()
	me, other := newUser(t, pool), newUser(t, pool)
	deleted := at
	for _, step := range []struct {
		user    string
		payload json.RawMessage
	}{
		{me, entryJSON(newID(t, pool), "2026-12-10", at, nil)},
		{me, entryJSON(newID(t, pool), "2026-12-10", at, &deleted)},
		{other, entryJSON(newID(t, pool), "2026-12-10", at, nil)},
	} {
		if err := put(t, pool, store, step.user, step.payload); err != nil {
			t.Fatal(err)
		}
	}

	got, err := store.Count(ctx, sync.NewQuerier(pool), me)

	if err != nil || got != 2 {
		t.Fatalf("Count = %d, %v; want 2 (one live, one tombstone)", got, err)
	}
}
