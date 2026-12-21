package sync_test

import (
	"context"
	"encoding/json"
	"fmt"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/diary"
	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/limits"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
	"example.com/lean-tracker/apps/api/internal/platform/testdb"
	"example.com/lean-tracker/apps/api/internal/products"
	"example.com/lean-tracker/apps/api/internal/settings"
	"example.com/lean-tracker/apps/api/internal/sync"
)

// These tests run the whole module (transport, use cases, unit of work and the real stores of the diary,
// products and settings) against the local Postgres named by TEST_DATABASE_URL. They are skipped when
// it is unset, so a plain `make test` stays database-free; `make test-go-db` requires the database (testdb.URL).

type fixedClock struct{ now time.Time }

func (c fixedClock) Now() time.Time { return c.now }

var now = time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)

// allowAll is a RateLimiter that never refuses; the rate limit has its own tests in the application package.
type allowAll struct{}

func (allowAll) Allow(context.Context, string, int, time.Duration) (bool, error) { return true, nil }

type env struct {
	handler *sync.Handler
	pool    *pgxpool.Pool
}

func newEnv(t *testing.T) *env {
	t.Helper()
	url := testdb.URL(t)
	pool, err := pgxpool.New(context.Background(), url)
	if err != nil {
		t.Fatalf("open pool: %v", err)
	}
	t.Cleanup(pool.Close)
	history := diary.NewSyncStore()
	stores := append([]sync.Store{history}, products.NewSyncStores()...)
	stores = append(stores, diary.NewMealsStore(), settings.NewSyncStore())
	return &env{handler: sync.New(pool, fixedClock{now}, allowAll{}, history, stores...), pool: pool}
}

func (e *env) newUser(t *testing.T) context.Context {
	t.Helper()
	var id string
	if err := e.pool.QueryRow(context.Background(), `insert into public.users (id) values (gen_random_uuid()) returning id::text`).Scan(&id); err != nil {
		t.Fatalf("insert user: %v", err)
	}
	t.Cleanup(func() { _, _ = e.pool.Exec(context.Background(), `delete from public.users where id = $1`, id) })
	return requestuser.WithUserID(context.Background(), id)
}

func (e *env) push(t *testing.T, ctx context.Context, body openapi.SyncPush) openapi.SyncPushResult {
	t.Helper()
	resp, err := e.handler.SyncPush(ctx, openapi.SyncPushRequestObject{Body: &body})
	if err != nil {
		t.Fatal(err)
	}
	ok, isOK := resp.(openapi.SyncPush200JSONResponse)
	if !isOK {
		t.Fatalf("push answered %#v; want 200", resp)
	}
	return openapi.SyncPushResult(ok)
}

func (e *env) pull(t *testing.T, ctx context.Context, cursor int64, from *time.Time) openapi.SyncPullResult {
	t.Helper()
	params := openapi.SyncPullParams{Cursor: cursor}
	if from != nil {
		day := from.Format(time.DateOnly)
		params.EntriesFrom = &day
	}
	resp, err := e.handler.SyncPull(ctx, openapi.SyncPullRequestObject{Params: params})
	if err != nil {
		t.Fatal(err)
	}
	ok, isOK := resp.(openapi.SyncPull200JSONResponse)
	if !isOK {
		t.Fatalf("pull answered %#v; want 200", resp)
	}
	return openapi.SyncPullResult(ok)
}

func entry(id uuid.UUID, date string, quantity float64, updated time.Time) openapi.SyncEntry {
	return openapi.SyncEntry{
		Id: id, EntryDate: date, Meal: "lunch", ProductName: "Oats",
		Source: openapi.SyncEntrySourceOff, BaseUnit: openapi.BaseUnit("g"), KcalPer100: 370, ProteinPer100: 13,
		FatPer100: 7, CarbsPer100: 60, Quantity: quantity, Unit: "g", UpdatedAt: updated,
	}
}

func ownProduct(id uuid.UUID, name, barcode string, updated time.Time) openapi.SyncOwnProduct {
	return openapi.SyncOwnProduct{
		Id: id, Name: name, Barcode: &barcode, BaseUnit: openapi.BaseUnit("g"), KcalPer100: 63,
		ProteinPer100: 11, FatPer100: 0.2, CarbsPer100: 4, UpdatedAt: updated,
	}
}

func favorite(id uuid.UUID, key string, updated time.Time, deleted *time.Time) openapi.SyncFavorite {
	return openapi.SyncFavorite{Id: id, ProductKey: key, ProductSnapshot: map[string]any{"name": "Skyr"}, UpdatedAt: updated, DeletedAt: deleted}
}

func goals(kcal int, updated time.Time) *openapi.SyncSettings {
	return &openapi.SyncSettings{GoalKcal: kcal, GoalProteinG: 100, GoalFatG: 60, GoalCarbsG: 250, UpdatedAt: updated}
}

func TestPushThenPullOnAnotherDeviceReturnsEveryCollection(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	entryID, productID, favID := uuid.New(), uuid.New(), uuid.New()
	at := now.Add(-time.Hour)

	result := e.push(t, ctx, openapi.SyncPush{
		Entries:   &[]openapi.SyncEntry{entry(entryID, "2026-12-10", 80, at)},
		Products:  &[]openapi.SyncOwnProduct{ownProduct(productID, "Skyr", "12345678", at)},
		Favorites: &[]openapi.SyncFavorite{favorite(favID, "own:"+productID.String(), at, nil)},
		Recents: &[]openapi.SyncRecent{{
			ProductKey: "off:5900000000000", ProductSnapshot: map[string]any{"name": "Cola"}, LastQuantity: 330, LastUnit: "ml", LastUsedAt: at,
		}},
		Settings: goals(2000, at),
	})
	if len(result.Rejected) != 0 {
		t.Fatalf("rejected: %+v", result.Rejected)
	}

	page := e.pull(t, ctx, 0, nil)

	if len(page.Entries) != 1 || len(page.Products) != 1 || len(page.Favorites) != 1 || len(page.Recents) != 1 || page.Settings == nil || page.HasMore {
		t.Fatalf("page = %+v", page)
	}
	if page.Settings.GoalKcal != 2000 || page.Entries[0].Quantity != 80 || page.NextCursor == 0 {
		t.Fatalf("page = %+v", page)
	}
	again := e.pull(t, ctx, page.NextCursor, nil)
	if len(again.Entries)+len(again.Products)+len(again.Favorites)+len(again.Recents) != 0 || again.Settings != nil || again.NextCursor != page.NextCursor {
		t.Fatalf("second pull = %+v; want nothing new", again)
	}
}

func TestLaterEditWinsWhicheverDeviceArrivesLast(t *testing.T) {
	// FR-013: two edits of one entry with different updated_at, the later one is stored.
	e := newEnv(t)
	ctx := e.newUser(t)
	id := uuid.New()
	older, newer := entry(id, "2026-12-10", 50, now.Add(-2*time.Hour)), entry(id, "2026-12-10", 90, now.Add(-time.Hour))

	e.push(t, ctx, openapi.SyncPush{Entries: &[]openapi.SyncEntry{newer}})
	late := e.push(t, ctx, openapi.SyncPush{Entries: &[]openapi.SyncEntry{older}})

	if len(late.Rejected) != 0 || len(late.ServerVersions.Entries) != 1 || late.ServerVersions.Entries[0].Quantity != 90 {
		t.Fatalf("late push = %+v; want the server version with quantity 90", late)
	}
	if got := e.pull(t, ctx, 0, nil).Entries; len(got) != 1 || got[0].Quantity != 90 {
		t.Fatalf("stored = %+v", got)
	}
}

func TestRepeatedPushOfTheSameRecordDoesNotBumpTheCursor(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	body := openapi.SyncPush{Entries: &[]openapi.SyncEntry{entry(uuid.New(), "2026-12-10", 80, now.Add(-time.Hour))}}
	e.push(t, ctx, body)
	cursor := e.pull(t, ctx, 0, nil).NextCursor

	again := e.push(t, ctx, body)

	if len(again.Rejected) != 0 || len(again.ServerVersions.Entries) != 0 {
		t.Fatalf("retry = %+v; want a plain acceptance", again)
	}
	if page := e.pull(t, ctx, cursor, nil); len(page.Entries) != 0 {
		t.Fatalf("a retried push made other devices pull a duplicate: %+v", page.Entries)
	}
}

func TestClockAheadIsClampedAndTheClampedVersionComesBack(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)

	result := e.push(t, ctx, openapi.SyncPush{Entries: &[]openapi.SyncEntry{entry(uuid.New(), "2026-12-10", 80, now.Add(72*time.Hour))}})

	if len(result.ServerVersions.Entries) != 1 || !result.ServerVersions.Entries[0].UpdatedAt.Equal(now) {
		t.Fatalf("versions = %+v; want updated_at clamped to %v", result.ServerVersions.Entries, now)
	}
}

func TestDeletedEntryComesBackAsTombstoneAndLaterEditRestoresIt(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	id := uuid.New()
	deleted := now.Add(-time.Hour)
	tomb := entry(id, "2026-12-10", 80, deleted)
	tomb.DeletedAt = &deleted
	e.push(t, ctx, openapi.SyncPush{Entries: &[]openapi.SyncEntry{tomb}})

	if got := e.pull(t, ctx, 0, nil).Entries; len(got) != 1 || got[0].DeletedAt == nil {
		t.Fatalf("pull = %+v; want a tombstone", got)
	}
	e.push(t, ctx, openapi.SyncPush{Entries: &[]openapi.SyncEntry{entry(id, "2026-12-10", 85, now.Add(-time.Minute))}})

	if got := e.pull(t, ctx, 0, nil).Entries; len(got) != 1 || got[0].DeletedAt != nil || got[0].Quantity != 85 {
		t.Fatalf("pull = %+v; want the restored entry", got)
	}
}

func TestInvalidRecordIsRejectedAndTheRestOfTheBatchIsStored(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	bad := entry(uuid.New(), "2026-12-10", 80, now.Add(-time.Hour))
	bad.Quantity = 1.25 // BR-003: one decimal at most
	good := entry(uuid.New(), "2026-12-10", 80, now.Add(-time.Hour))

	result := e.push(t, ctx, openapi.SyncPush{Entries: &[]openapi.SyncEntry{bad, good}})

	if len(result.Rejected) != 1 || result.Rejected[0].Code != openapi.SyncRejectionCodeVALIDATIONERROR || result.Rejected[0].Key != bad.Id.String() {
		t.Fatalf("rejected = %+v", result.Rejected)
	}
	if got := e.pull(t, ctx, 0, nil).Entries; len(got) != 1 || got[0].Id != good.Id {
		t.Fatalf("stored = %+v; want only the good entry", got)
	}
}

func TestAnotherUsersEntryIdIsForbiddenAndLeaksNothing(t *testing.T) {
	e := newEnv(t)
	owner, intruder := e.newUser(t), e.newUser(t)
	id := uuid.New()
	e.push(t, owner, openapi.SyncPush{Entries: &[]openapi.SyncEntry{entry(id, "2026-12-10", 80, now.Add(-time.Hour))}})

	result := e.push(t, intruder, openapi.SyncPush{Entries: &[]openapi.SyncEntry{entry(id, "2026-12-10", 99, now.Add(-time.Minute))}})

	if len(result.Rejected) != 1 || result.Rejected[0].Code != openapi.SyncRejectionCodeFORBIDDEN || len(result.ServerVersions.Entries) != 0 {
		t.Fatalf("result = %+v; want FORBIDDEN with no version", result)
	}
	if got := e.pull(t, owner, 0, nil).Entries; len(got) != 1 || got[0].Quantity != 80 {
		t.Fatalf("owner's entry changed: %+v", got)
	}
	if got := e.pull(t, intruder, 0, nil).Entries; len(got) != 0 {
		t.Fatalf("intruder sees %+v", got)
	}
}

func TestDuplicateBarcodeIsRejectedWithTheServerVersionOfTheExistingProduct(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	first, second := uuid.New(), uuid.New()
	e.push(t, ctx, openapi.SyncPush{Products: &[]openapi.SyncOwnProduct{ownProduct(first, "First", "12345678", now.Add(-2*time.Hour))}})
	// The second device created the same barcode under another id, then edits the first one into a clash.
	e.push(t, ctx, openapi.SyncPush{Products: &[]openapi.SyncOwnProduct{ownProduct(second, "Second", "87654321", now.Add(-2*time.Hour))}})

	result := e.push(t, ctx, openapi.SyncPush{Products: &[]openapi.SyncOwnProduct{ownProduct(second, "Second", "12345678", now.Add(-time.Hour))}})

	if len(result.Rejected) != 1 || result.Rejected[0].Code != openapi.SyncRejectionCodeDUPLICATEBARCODE {
		t.Fatalf("rejected = %+v", result.Rejected)
	}
	if len(result.ServerVersions.Products) != 1 || result.ServerVersions.Products[0].Id != second || *result.ServerVersions.Products[0].Barcode != "87654321" {
		t.Fatalf("versions = %+v; want the stored version of the second product", result.ServerVersions.Products)
	}
}

func TestSecondDeviceFavoriteOfTheSameKeyKeepsOneRowAndLaterActionWins(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	const key = "off:5900000000000"
	deleted := now.Add(-time.Minute)
	e.push(t, ctx, openapi.SyncPush{Favorites: &[]openapi.SyncFavorite{favorite(uuid.New(), key, now.Add(-time.Hour), nil)}})

	e.push(t, ctx, openapi.SyncPush{Favorites: &[]openapi.SyncFavorite{favorite(uuid.New(), key, deleted, &deleted)}})

	got := e.pull(t, ctx, 0, nil).Favorites
	if len(got) != 1 || got[0].DeletedAt == nil {
		t.Fatalf("favorites = %+v; want one row, removed by the later action", got)
	}
}

func TestRecentsAreTrimmedToTwentyAfterAPush(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	var recents []openapi.SyncRecent
	for i := range 25 {
		recents = append(recents, openapi.SyncRecent{
			ProductKey: fmt.Sprintf("off:59000000000%02d", i), ProductSnapshot: map[string]any{}, LastQuantity: 1, LastUnit: "g",
			LastUsedAt: now.Add(-time.Duration(i+1) * time.Hour),
		})
	}

	e.push(t, ctx, openapi.SyncPush{Recents: &recents})

	if got := e.pull(t, ctx, 0, nil).Recents; len(got) != 20 {
		t.Fatalf("recents = %d; want 20", len(got))
	}
}

func TestFirstPullOfANewDeviceKeepsRecentDaysAndEntriesEndpointServesTheRest(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	oldID, newID := uuid.New(), uuid.New()
	e.push(t, ctx, openapi.SyncPush{Entries: &[]openapi.SyncEntry{
		entry(oldID, "2026-11-01", 80, now.Add(-time.Hour)), entry(newID, "2026-12-09", 80, now.Add(-time.Hour)),
	}})
	from := time.Date(2026, 12, 4, 0, 0, 0, 0, time.UTC)

	first := e.pull(t, ctx, 0, &from)

	if len(first.Entries) != 1 || first.Entries[0].Id != newID {
		t.Fatalf("first pull = %+v; want only the recent entry", first.Entries)
	}
	resp, err := e.handler.SyncEntries(ctx, openapi.SyncEntriesRequestObject{Params: openapi.SyncEntriesParams{
		From: "2026-10-01",
		To:   "2026-12-03",
	}})
	if err != nil {
		t.Fatal(err)
	}
	page, ok := resp.(openapi.SyncEntries200JSONResponse)
	if !ok || len(page.Items) != 1 || page.Items[0].Id != oldID || page.HasOlder {
		t.Fatalf("entries = %#v", resp)
	}
}

func TestSettingsLaterGoalsWin(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)

	e.push(t, ctx, openapi.SyncPush{Settings: goals(2500, now.Add(-time.Hour))})
	late := e.push(t, ctx, openapi.SyncPush{Settings: goals(1800, now.Add(-2*time.Hour))})

	if late.ServerVersions.Settings == nil || late.ServerVersions.Settings.GoalKcal != 2500 {
		t.Fatalf("late push = %+v; want the server goals back", late)
	}
	if got := e.pull(t, ctx, 0, nil).Settings; got == nil || got.GoalKcal != 2500 {
		t.Fatalf("stored goals = %+v", got)
	}
}

func TestPushResultJSONHasNoNullArrays(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)

	result := e.push(t, ctx, openapi.SyncPush{})

	raw, _ := json.Marshal(result)
	var m map[string]any
	_ = json.Unmarshal(raw, &m)
	if m["rejected"] == nil {
		t.Fatalf("rejected is null: %s", raw)
	}
}

func (e *env) entriesPage(t *testing.T, ctx context.Context, from, to string) openapi.SyncEntryPage {
	t.Helper()
	resp, err := e.handler.SyncEntries(ctx, openapi.SyncEntriesRequestObject{Params: openapi.SyncEntriesParams{From: from, To: to}})
	if err != nil {
		t.Fatal(err)
	}
	ok, isOK := resp.(openapi.SyncEntries200JSONResponse)
	if !isOK {
		t.Fatalf("entries answered %#v; want 200", resp)
	}
	return openapi.SyncEntryPage(ok)
}

func TestAnotherUsersDataNeverComesBackFromPullOrEntries(t *testing.T) {
	e := newEnv(t)
	a, b := e.newUser(t), e.newUser(t)
	productID := uuid.New()
	at := now.Add(-time.Hour)
	e.push(t, a, openapi.SyncPush{
		Entries:   &[]openapi.SyncEntry{entry(uuid.New(), "2026-12-10", 80, at)},
		Products:  &[]openapi.SyncOwnProduct{ownProduct(productID, "Skyr", "12345678", at)},
		Favorites: &[]openapi.SyncFavorite{favorite(uuid.New(), "own:"+productID.String(), at, nil)},
		Recents: &[]openapi.SyncRecent{{
			ProductKey: "off:5900000000000", ProductSnapshot: map[string]any{"name": "Cola"}, LastQuantity: 330, LastUnit: "ml", LastUsedAt: at,
		}},
		Settings: goals(2000, at),
	})
	from := time.Date(2026, 12, 4, 0, 0, 0, 0, time.UTC)

	own := e.pull(t, a, 0, &from)
	ownEntries := e.entriesPage(t, a, "2026-12-01", "2026-12-10")
	if len(own.Entries) != 1 || len(own.Products) != 1 || len(own.Favorites) != 1 || len(own.Recents) != 1 || own.Settings == nil || len(ownEntries.Items) != 1 {
		t.Fatalf("control: A's own pull = %+v, entries = %+v; want one record of each collection", own, ownEntries)
	}

	other := e.pull(t, b, 0, &from)
	otherEntries := e.entriesPage(t, b, "2026-12-01", "2026-12-10")

	if len(other.Entries)+len(other.Products)+len(other.Favorites)+len(other.Recents) != 0 || other.Settings != nil || other.NextCursor != 0 || other.HasMore {
		t.Fatalf("B's pull = %+v; want nothing of A's", other)
	}
	if len(otherEntries.Items) != 0 || otherEntries.HasOlder {
		t.Fatalf("B's entries = %+v; want nothing of A's", otherEntries)
	}
}

func TestPullPagesThroughMoreThanOnePageWithoutSkippingOrRepeating(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	at := now.Add(-time.Hour)
	entries := func(n int) *[]openapi.SyncEntry {
		batch := make([]openapi.SyncEntry, n)
		for i := range batch {
			batch[i] = entry(uuid.New(), "2026-12-10", 80, at)
		}
		return &batch
	}
	favorites := make([]openapi.SyncFavorite, 300)
	for i := range favorites {
		favorites[i] = favorite(uuid.New(), fmt.Sprintf("off:%013d", i), at, nil)
	}
	// Three pushes, each within the push limit; together more than two pull pages from two tables.
	for _, body := range []openapi.SyncPush{{Entries: entries(400)}, {Entries: entries(400)}, {Favorites: &favorites}} {
		if result := e.push(t, ctx, body); len(result.Rejected) != 0 {
			t.Fatalf("rejected: %+v", result.Rejected)
		}
	}

	seen := map[string]bool{}
	var cursor int64
	for pages := 0; ; pages++ {
		if pages > 10 {
			t.Fatal("pull did not finish within 10 pages")
		}
		page := e.pull(t, ctx, cursor, nil)
		count := len(page.Entries) + len(page.Favorites)
		if count > limits.SyncPageMax {
			t.Fatalf("page %d has %d records; want at most %d", pages, count, limits.SyncPageMax)
		}
		for _, item := range page.Entries {
			key := "entry:" + item.Id.String()
			if seen[key] {
				t.Fatalf("%s came back twice", key)
			}
			seen[key] = true
		}
		for _, item := range page.Favorites {
			key := "favorite:" + item.ProductKey
			if seen[key] {
				t.Fatalf("%s came back twice", key)
			}
			seen[key] = true
		}
		cursor = page.NextCursor
		if !page.HasMore {
			break
		}
	}

	if len(seen) != 1100 {
		t.Fatalf("pulled %d distinct records; want 1100", len(seen))
	}
	if rest := e.pull(t, ctx, cursor, nil); len(rest.Entries)+len(rest.Favorites) != 0 || rest.HasMore {
		t.Fatalf("pull after the last cursor = %+v; want nothing", rest)
	}
}

func meal(id string, name *string, position int, updated time.Time, deleted *time.Time) openapi.SyncMeal {
	return openapi.SyncMeal{Id: id, Name: name, Position: position, UpdatedAt: updated, DeletedAt: deleted}
}

func TestMealsRoundTripAndLaterEditWins(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	custom := "Przekąska"
	renamed := "Podwieczorek"
	first := e.push(t, ctx, openapi.SyncPush{Meals: &[]openapi.SyncMeal{
		meal("breakfast", nil, 0, now.Add(-time.Hour), nil),
		meal("7f0c2b5e-4f3b-4c3e-9a55-0d3f6a1b2c3d", &custom, 1, now.Add(-time.Hour), nil),
	}})
	if len(first.Rejected) != 0 {
		t.Fatalf("rejected %+v; want none", first.Rejected)
	}

	// A later rename wins; an older one sent afterwards is ignored.
	e.push(t, ctx, openapi.SyncPush{Meals: &[]openapi.SyncMeal{meal("7f0c2b5e-4f3b-4c3e-9a55-0d3f6a1b2c3d", &renamed, 2, now.Add(-time.Minute), nil)}})
	e.push(t, ctx, openapi.SyncPush{Meals: &[]openapi.SyncMeal{meal("7f0c2b5e-4f3b-4c3e-9a55-0d3f6a1b2c3d", &custom, 5, now.Add(-30*time.Minute), nil)}})

	pulled := e.pull(t, ctx, 0, nil)
	if len(pulled.Meals) != 2 {
		t.Fatalf("pulled %d meals; want 2: %+v", len(pulled.Meals), pulled.Meals)
	}
	for _, m := range pulled.Meals {
		if m.Id == "7f0c2b5e-4f3b-4c3e-9a55-0d3f6a1b2c3d" && (m.Name == nil || *m.Name != renamed || m.Position != 2) {
			t.Errorf("custom meal = %+v; want the later edit (name %q, position 2)", m, renamed)
		}
		if m.Id == "breakfast" && m.Name != nil {
			t.Errorf("default meal name = %v; want null", *m.Name)
		}
	}
}

func TestDeletedMealComesBackAsTombstone(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	deleted := now.Add(-time.Minute)
	e.push(t, ctx, openapi.SyncPush{Meals: &[]openapi.SyncMeal{meal("snack", nil, 3, deleted, &deleted)}})

	pulled := e.pull(t, ctx, 0, nil)

	if len(pulled.Meals) != 1 || pulled.Meals[0].DeletedAt == nil {
		t.Fatalf("pulled %+v; want one tombstone", pulled.Meals)
	}
}

func TestInvalidMealIsRejectedAndTheRestIsStored(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	blank := "   "

	res := e.push(t, ctx, openapi.SyncPush{Meals: &[]openapi.SyncMeal{
		meal("lunch", &blank, 2, now.Add(-time.Hour), nil),
		meal("dinner", nil, 4, now.Add(-time.Hour), nil),
	}})

	if len(res.Rejected) != 1 || res.Rejected[0].Collection != openapi.SyncCollectionMeals || res.Rejected[0].Key != "lunch" {
		t.Fatalf("rejected %+v; want only the meal lunch", res.Rejected)
	}
	if pulled := e.pull(t, ctx, 0, nil); len(pulled.Meals) != 1 || pulled.Meals[0].Id != "dinner" {
		t.Fatalf("pulled %+v; want only dinner", pulled.Meals)
	}
}

func TestTwoUsersCanHaveTheSameDefaultMealIdWithoutSeeingEachOther(t *testing.T) {
	e := newEnv(t)
	a, b := e.newUser(t), e.newUser(t)
	nameA, nameB := "Mój lunch", "Obiad B"
	e.push(t, a, openapi.SyncPush{Meals: &[]openapi.SyncMeal{meal("lunch", &nameA, 2, now.Add(-time.Hour), nil)}})
	e.push(t, b, openapi.SyncPush{Meals: &[]openapi.SyncMeal{meal("lunch", &nameB, 2, now.Add(-time.Hour), nil)}})

	pulledA, pulledB := e.pull(t, a, 0, nil), e.pull(t, b, 0, nil)

	if len(pulledA.Meals) != 1 || *pulledA.Meals[0].Name != nameA || len(pulledB.Meals) != 1 || *pulledB.Meals[0].Name != nameB {
		t.Fatalf("A %+v, B %+v; each user must see only their own lunch", pulledA.Meals, pulledB.Meals)
	}
}

func TestEntryWithAnUnknownMealIdIsAccepted(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	en := entry(uuid.New(), "2026-12-10", 80, now.Add(-time.Hour))
	en.Meal = "7f0c2b5e-4f3b-4c3e-9a55-0d3f6a1b2c3d"

	res := e.push(t, ctx, openapi.SyncPush{Entries: &[]openapi.SyncEntry{en}})

	if len(res.Rejected) != 0 {
		t.Fatalf("rejected %+v; want none", res.Rejected)
	}
}

func manyMeals(n int, prefix string, updated time.Time) []openapi.SyncMeal {
	meals := make([]openapi.SyncMeal, n)
	for i := range meals {
		meals[i] = meal(fmt.Sprintf("%s-%d", prefix, i), nil, i, updated, nil)
	}
	return meals
}

func (e *env) pushStatus(t *testing.T, ctx context.Context, body openapi.SyncPush) openapi.SyncPushResponseObject {
	t.Helper()
	resp, err := e.handler.SyncPush(ctx, openapi.SyncPushRequestObject{Body: &body})
	if err != nil {
		t.Fatal(err)
	}
	return resp
}

func TestPushOnTheMealCapIsStoredAndOneMoreIsRefusedAsAWhole(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	at := now.Add(-time.Hour)
	full := manyMeals(limits.SyncMealsMax, "m", at)
	if _, ok := e.pushStatus(t, ctx, openapi.SyncPush{Meals: &full}).(openapi.SyncPush200JSONResponse); !ok {
		t.Fatal("a push that fills the cap exactly was refused")
	}

	extra := []openapi.SyncMeal{meal("one-more", nil, 0, at, nil)}
	entries := []openapi.SyncEntry{entry(uuid.New(), "2026-12-10", 80, at)}
	resp := e.pushStatus(t, ctx, openapi.SyncPush{Meals: &extra, Entries: &entries})

	refused, ok := resp.(openapi.SyncPush409JSONResponse)
	if !ok || refused.Code != openapi.ErrorCodeQUOTAEXCEEDED {
		t.Fatalf("answer = %#v; want 409 QUOTA_EXCEEDED", resp)
	}
	pulled := e.pull(t, ctx, 0, nil)
	if len(pulled.Meals) != limits.SyncMealsMax || len(pulled.Entries) != 0 {
		t.Fatalf("meals = %d entries = %d; want the refused push stored nowhere", len(pulled.Meals), len(pulled.Entries))
	}
}

func TestTombstonesCountTowardTheCapButEditsOfHeldRowsPass(t *testing.T) {
	e := newEnv(t)
	ctx := e.newUser(t)
	at := now.Add(-time.Hour)
	full := manyMeals(limits.SyncMealsMax, "m", at)
	deleted := at
	full[0].DeletedAt = &deleted
	e.push(t, ctx, openapi.SyncPush{Meals: &full})

	extra := []openapi.SyncMeal{meal("one-more", nil, 0, at, nil)}
	if _, ok := e.pushStatus(t, ctx, openapi.SyncPush{Meals: &extra}).(openapi.SyncPush409JSONResponse); !ok {
		t.Fatal("a new row was accepted although a deleted row still counts")
	}
	revived := []openapi.SyncMeal{meal("m-0", nil, 0, now.Add(-time.Minute), nil)}
	if _, ok := e.pushStatus(t, ctx, openapi.SyncPush{Meals: &revived}).(openapi.SyncPush200JSONResponse); !ok {
		t.Fatal("an edit of a row the user already holds was refused at the cap")
	}
}

func TestMealCapIsPerUser(t *testing.T) {
	e := newEnv(t)
	first, second := e.newUser(t), e.newUser(t)
	at := now.Add(-time.Hour)
	full := manyMeals(limits.SyncMealsMax, "m", at)
	e.push(t, first, openapi.SyncPush{Meals: &full})

	own := manyMeals(limits.SyncMealsMax, "m", at)
	if _, ok := e.pushStatus(t, second, openapi.SyncPush{Meals: &own}).(openapi.SyncPush200JSONResponse); !ok {
		t.Fatal("the cap of one user stopped another user")
	}
}
