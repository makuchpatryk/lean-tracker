package infrastructure_test

import (
	"context"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
	"example.com/lean-tracker/apps/api/internal/products/internal/infrastructure"
)

const dbDir = "../../../../db"

// freshDatabase creates an empty database on the server named by TEST_DATABASE_URL, applies the local
// auth stub and the migrations before stopBefore (all when empty), and returns a pool on it. The test
// is skipped when the variable is unset, so a plain `make test` stays database-free. The database is
// dropped when the test ends, so it never touches the local development database.
func freshDatabase(t *testing.T, stopBefore string) *pgxpool.Pool {
	t.Helper()
	url := os.Getenv("TEST_DATABASE_URL")
	if url == "" {
		t.Skip("TEST_DATABASE_URL not set")
	}
	ctx := context.Background()
	admin, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatalf("open admin pool: %v", err)
	}
	t.Cleanup(admin.Close)

	name := fmt.Sprintf("products_test_%d", time.Now().UnixNano())
	if _, err := admin.Exec(ctx, `create database `+name); err != nil {
		t.Fatalf("create database: %v", err)
	}
	t.Cleanup(func() { _, _ = admin.Exec(context.Background(), `drop database `+name+` with (force)`) })

	cfg, err := pgxpool.ParseConfig(url)
	if err != nil {
		t.Fatalf("parse url: %v", err)
	}
	cfg.ConnConfig.Database = name
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		t.Fatalf("open pool: %v", err)
	}
	t.Cleanup(pool.Close)

	files := []string{filepath.Join(dbDir, "local", "00_auth_stub.sql")}
	migrations, err := filepath.Glob(filepath.Join(dbDir, "migrations", "*.sql"))
	if err != nil {
		t.Fatal(err)
	}
	sort.Strings(migrations)
	for _, m := range migrations {
		if stopBefore != "" && filepath.Base(m) >= stopBefore {
			break
		}
		files = append(files, m)
	}
	for _, f := range files {
		sql, err := os.ReadFile(f) //nolint:gosec // G304: f comes from the repo's own db directory
		if err != nil {
			t.Fatalf("read %s: %v", f, err)
		}
		if _, err := pool.Exec(ctx, string(sql)); err != nil {
			t.Fatalf("apply %s: %v", f, err)
		}
	}
	return pool
}

func newUser(t *testing.T, pool *pgxpool.Pool) string {
	t.Helper()
	var id string
	if err := pool.QueryRow(context.Background(), `insert into auth.users (id) values (gen_random_uuid()) returning id::text`).Scan(&id); err != nil {
		t.Fatalf("insert auth user: %v", err)
	}
	return id
}

func newID(t *testing.T, pool *pgxpool.Pool) string {
	t.Helper()
	var id string
	if err := pool.QueryRow(context.Background(), `select gen_random_uuid()::text`).Scan(&id); err != nil {
		t.Fatal(err)
	}
	return id
}

func ptr(v float64) *float64 { return &v }

var now = time.Date(2026, 12, 8, 10, 0, 0, 0, time.UTC)

func own(id, owner, name, barcode string, shared bool) domain.Product {
	return domain.Product{
		ID: id, Source: domain.SourceOwn, OwnerID: owner, IsShared: shared, UpdatedAt: now,
		Fields: domain.Fields{Name: name, Barcode: barcode, BaseUnit: domain.UnitGram, Kcal: ptr(100), Protein: 1, Fat: 2, Carbs: 3},
	}
}

func off(name, barcode string) domain.Product {
	return domain.Product{
		ID: domain.OFFID(barcode), Source: domain.SourceOff, UpdatedAt: now,
		Fields: domain.Fields{Name: name, Barcode: barcode, BaseUnit: domain.UnitGram, Kcal: ptr(50)},
	}
}

func mustCreate(t *testing.T, repo *infrastructure.Repository, p domain.Product) {
	t.Helper()
	if err := repo.Create(context.Background(), p); err != nil {
		t.Fatalf("create %s: %v", p.Fields.Name, err)
	}
}

func mustSaveOFF(t *testing.T, repo *infrastructure.Repository, ps ...domain.Product) {
	t.Helper()
	if err := repo.SaveOFF(context.Background(), ps); err != nil {
		t.Fatalf("save OFF: %v", err)
	}
}

func names(ps []domain.Product) []string {
	out := make([]string, len(ps))
	for i, p := range ps {
		out[i] = p.Fields.Name
	}
	return out
}

func TestSearchOrdersOwnSharedOffAndMatchesSubstrings(t *testing.T) {
	// FR-006, Q9: own, then shared, then OFF; ILIKE finds a substring in any case.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, other := newUser(t, pool), newUser(t, pool)
	mustSaveOFF(t, repo, off("Skyr off", "11111111"))
	mustCreate(t, repo, own(newID(t, pool), other, "Skyr shared", "", true))
	mustCreate(t, repo, own(newID(t, pool), me, "Skyr mine", "", false))
	mustCreate(t, repo, own(newID(t, pool), other, "Skyr private", "", false))

	got, err := repo.Search(ctx, me, "KYR")
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"Skyr mine", "Skyr shared", "Skyr off"}
	if strings.Join(names(got), "|") != strings.Join(want, "|") {
		t.Errorf("results = %v, want %v", names(got), want)
	}
}

func TestSearchTreatsWildcardsLiterally(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me := newUser(t, pool)
	mustCreate(t, repo, own(newID(t, pool), me, "Skyr", "", false))
	mustCreate(t, repo, own(newID(t, pool), me, "100% juice", "", false))

	got, err := repo.Search(ctx, me, "%")
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != 1 || got[0].Fields.Name != "100% juice" {
		t.Errorf("results = %v, want only the name containing a percent sign", names(got))
	}
}

func TestSearchLimitsResultsToThirty(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me := newUser(t, pool)
	for i := 0; i < 35; i++ {
		mustCreate(t, repo, own(newID(t, pool), me, fmt.Sprintf("Bar %02d", i), "", false))
	}
	got, err := repo.Search(ctx, me, "bar")
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != 30 {
		t.Errorf("got %d results, want 30", len(got))
	}
}

func TestOthersPrivateProductsAreInvisible(t *testing.T) {
	// BR-001, BR-009: another user's private product is not found by search, barcode or id.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, other := newUser(t, pool), newUser(t, pool)
	secret := own(newID(t, pool), other, "Secret recipe", "12345678", false)
	mustCreate(t, repo, secret)

	if got, err := repo.Search(ctx, me, "secret"); err != nil || len(got) != 0 {
		t.Errorf("search: %v, %v, want nothing", names(got), err)
	}
	if got, err := repo.ByBarcode(ctx, me, "12345678"); err != nil || len(got) != 0 {
		t.Errorf("barcode: %v, %v, want nothing", names(got), err)
	}
	if _, err := repo.Get(ctx, me, secret.ID); !errors.Is(err, domain.ErrNotFound) {
		t.Errorf("get: want ErrNotFound, got %v", err)
	}
	if _, err := repo.Get(ctx, other, secret.ID); err != nil {
		t.Errorf("the author must see it: %v", err)
	}
}

func TestSharedProductDisappearsWhenUnshared(t *testing.T) {
	// BR-009: is_shared false removes the product from other users' results.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, author := newUser(t, pool), newUser(t, pool)
	p := own(newID(t, pool), author, "Shared skyr", "", true)
	mustCreate(t, repo, p)
	if got, _ := repo.Search(ctx, me, "shared"); len(got) != 1 {
		t.Fatalf("shared product must be found, got %v", names(got))
	}

	p.IsShared = false
	if err := repo.Update(ctx, p); err != nil {
		t.Fatal(err)
	}
	if got, _ := repo.Search(ctx, me, "shared"); len(got) != 0 {
		t.Errorf("unshared product must not be found, got %v", names(got))
	}
}

func TestByBarcodeReturnsOwnSharedAndOffCandidates(t *testing.T) {
	// Q16: two shared products with one barcode both come back, beside own and OFF.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, u1, u2 := newUser(t, pool), newUser(t, pool), newUser(t, pool)
	mustSaveOFF(t, repo, off("Off", "12345678"))
	mustCreate(t, repo, own(newID(t, pool), u1, "Shared 1", "12345678", true))
	mustCreate(t, repo, own(newID(t, pool), u2, "Shared 2", "12345678", true))
	mustCreate(t, repo, own(newID(t, pool), me, "Mine", "12345678", false))

	got, err := repo.ByBarcode(ctx, me, "12345678")
	if err != nil {
		t.Fatal(err)
	}
	gotNames := names(got)
	sort.Strings(gotNames)
	if strings.Join(gotNames, "|") != "Mine|Off|Shared 1|Shared 2" {
		t.Errorf("candidates = %v", gotNames)
	}
}

func TestOwnBarcodeIsUniquePerOwnerAmongLiveProducts(t *testing.T) {
	// D-68: unique per owner for live rows; a deleted product's barcode can be reused.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, other := newUser(t, pool), newUser(t, pool)
	first := own(newID(t, pool), me, "First", "12345678", false)
	mustCreate(t, repo, first)

	if err := repo.Create(ctx, own(newID(t, pool), me, "Second", "12345678", false)); !errors.Is(err, domain.ErrDuplicateBarcode) {
		t.Errorf("same owner: want ErrDuplicateBarcode, got %v", err)
	}
	mustCreate(t, repo, own(newID(t, pool), other, "Theirs", "12345678", false))
	if err := repo.Create(ctx, first); !errors.Is(err, domain.ErrIDTaken) {
		t.Errorf("same id: want ErrIDTaken, got %v", err)
	}
	if err := repo.SoftDelete(ctx, me, first.ID, now); err != nil {
		t.Fatal(err)
	}
	mustCreate(t, repo, own(newID(t, pool), me, "Reused", "12345678", false))
}

func TestUpdateRejectsDuplicateBarcodeOfTheSameOwner(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me := newUser(t, pool)
	mustCreate(t, repo, own(newID(t, pool), me, "First", "12345678", false))
	second := own(newID(t, pool), me, "Second", "87654321", false)
	mustCreate(t, repo, second)

	second.Fields.Barcode = "12345678"
	if err := repo.Update(ctx, second); !errors.Is(err, domain.ErrDuplicateBarcode) {
		t.Errorf("want ErrDuplicateBarcode, got %v", err)
	}
}

func TestSoftDeleteHidesProductAndOnlyTheAuthorCanDelete(t *testing.T) {
	// FR-008, BR-009: delete is soft and author-only.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, other := newUser(t, pool), newUser(t, pool)
	p := own(newID(t, pool), me, "Mine", "", true)
	mustCreate(t, repo, p)

	if err := repo.SoftDelete(ctx, other, p.ID, now); !errors.Is(err, domain.ErrNotFound) {
		t.Errorf("other user: want ErrNotFound, got %v", err)
	}
	if err := repo.SoftDelete(ctx, me, p.ID, now); err != nil {
		t.Fatal(err)
	}
	if _, err := repo.Get(ctx, me, p.ID); !errors.Is(err, domain.ErrNotFound) {
		t.Errorf("deleted product must not be found, got %v", err)
	}
	if got, _ := repo.Search(ctx, other, "mine"); len(got) != 0 {
		t.Errorf("deleted product must not be searched, got %v", names(got))
	}
	var rows int
	if err := pool.QueryRow(ctx, `select count(*) from products where id = $1::uuid and deleted_at is not null`, p.ID).Scan(&rows); err != nil || rows != 1 {
		t.Errorf("the row must stay with deleted_at set: %d, %v", rows, err)
	}
}

func TestOFFBarcodeIsUniqueAmongLiveRows(t *testing.T) {
	// 0006: one live OFF row per barcode.
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	first := off("First", "12345678")
	mustSaveOFF(t, repo, first)

	second := off("Second", "12345678")
	second.ID = newID(t, pool)
	if err := repo.SaveOFF(context.Background(), []domain.Product{second}); err == nil {
		t.Error("a second live OFF row with the same barcode must be rejected")
	}
}

func TestSaveOFFUpsertsByIDAndKeepsManualFields(t *testing.T) {
	// Q6: the stored manual_fields round-trip, and an upsert changes the other fields.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	p := off("Skyr", "12345678")
	p.ManualFields = []domain.Field{domain.FieldKcal}
	p.Fields.Kcal = ptr(70)
	mustSaveOFF(t, repo, p)

	stored, err := repo.OFFByBarcodes(ctx, []string{"12345678"})
	if err != nil {
		t.Fatal(err)
	}
	got := stored["12345678"]
	if len(got.ManualFields) != 1 || got.ManualFields[0] != domain.FieldKcal || *got.Fields.Kcal != 70 {
		t.Fatalf("stored = %+v", got)
	}

	incoming := off("Skyr naturalny", "12345678")
	incoming.Fields.Kcal = ptr(65)
	incoming.Fields.Protein = 11
	merged := domain.Product{
		ID: got.ID, Source: domain.SourceOff, ManualFields: got.ManualFields, UpdatedAt: now.Add(time.Hour),
		Fields: domain.MergeOFF(got.Fields, incoming.Fields, got.ManualFields),
	}
	mustSaveOFF(t, repo, merged)

	again, _ := repo.OFFByBarcodes(ctx, []string{"12345678"})
	result := again["12345678"]
	if *result.Fields.Kcal != 70 || result.Fields.Name != "Skyr naturalny" || result.Fields.Protein != 11 {
		t.Errorf("after merge = %+v", result.Fields)
	}
	var count int
	if err := pool.QueryRow(ctx, `select count(*) from products where source = 'off'`).Scan(&count); err != nil || count != 1 {
		t.Errorf("OFF rows = %d, %v, want 1", count, err)
	}
}

func TestSaveOFFNeverOverwritesAnOwnProduct(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me := newUser(t, pool)
	mine := own(newID(t, pool), me, "Mine", "", false)
	mustCreate(t, repo, mine)

	hijack := off("Hijack", "12345678")
	hijack.ID = mine.ID
	mustSaveOFF(t, repo, hijack)

	got, err := repo.Get(ctx, me, mine.ID)
	if err != nil || got.Fields.Name != "Mine" || got.Source != domain.SourceOwn {
		t.Errorf("own product = %+v, %v, want it unchanged", got, err)
	}
}

func TestIncompleteOFFRowIsHiddenAndListed(t *testing.T) {
	// 0006 and the gaps report: an OFF row without kcal is stored hidden; a visible one needs both.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me := newUser(t, pool)
	gap := off("No kcal", "22222222")
	gap.Fields.Kcal = nil
	gap.DeletedAt = &now
	mustSaveOFF(t, repo, gap, off("Complete", "33333333"))

	if got, _ := repo.Search(ctx, me, "kcal"); len(got) != 0 {
		t.Errorf("the gap row must be invisible, got %v", names(got))
	}
	var listed []string
	if err := repo.EachIncompleteOFF(ctx, func(p domain.Product) error {
		listed = append(listed, p.Fields.Barcode)
		return nil
	}); err != nil {
		t.Fatal(err)
	}
	if len(listed) != 1 || listed[0] != "22222222" {
		t.Errorf("gaps = %v, want [22222222]", listed)
	}

	visibleGap := gap
	visibleGap.DeletedAt = nil
	if err := repo.SaveOFF(ctx, []domain.Product{visibleGap}); err == nil {
		t.Error("an incomplete OFF row must not be saved visible (products_complete_check)")
	}
}

func TestHideUnseenOFFHidesOnlyOlderLiveRows(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me := newUser(t, pool)
	stale := off("Stale", "11111111")
	stale.UpdatedAt = now.Add(-time.Hour)
	fresh := off("Fresh", "22222222")
	mustSaveOFF(t, repo, stale, fresh)
	mustCreate(t, repo, func() domain.Product {
		p := own(newID(t, pool), me, "Own old", "", false)
		p.UpdatedAt = now.Add(-time.Hour)
		return p
	}())

	hidden, err := repo.HideUnseenOFF(ctx, now, now)
	if err != nil || hidden != 1 {
		t.Fatalf("hidden = %d, %v, want 1", hidden, err)
	}
	if got, _ := repo.Search(ctx, me, "stale"); len(got) != 0 {
		t.Error("the stale OFF product must be hidden")
	}
	if got, _ := repo.Search(ctx, me, "fresh"); len(got) != 1 {
		t.Error("the fresh OFF product must stay visible")
	}
	if got, _ := repo.Search(ctx, me, "own old"); len(got) != 1 {
		t.Error("an own product must never be hidden by the sync")
	}
}

func TestSearchTimeoutReturnsEmptyList(t *testing.T) {
	// Q26: past statement_timeout the answer is an empty list, not an error.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	me := newUser(t, pool)
	if _, err := pool.Exec(ctx, `insert into products (id, source, name, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, updated_at)
select gen_random_uuid(), 'off', 'product ' || g || ' ab', 'g', 1, 0, 0, 0, now() from generate_series(1, 300000) g`); err != nil {
		t.Fatalf("seed: %v", err)
	}
	repo := infrastructure.NewRepository(pool).WithSearchTimeout(time.Millisecond)

	got, err := repo.Search(ctx, me, "ab")
	if err != nil {
		t.Fatalf("a timeout must not be an error, got %v", err)
	}
	if len(got) != 0 {
		t.Errorf("got %d results, want an empty list after the timeout", len(got))
	}
}

func TestLockerAllowsOneHolder(t *testing.T) {
	// Q12: a second run cannot take the lock while the first holds it.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	locker := infrastructure.NewLocker(pool)

	unlock, acquired, err := locker.TryLock(ctx)
	if err != nil || !acquired {
		t.Fatalf("first lock: %v, %v", acquired, err)
	}
	if _, second, err := locker.TryLock(ctx); err != nil || second {
		t.Fatalf("second lock while held: acquired=%v err=%v, want not acquired", second, err)
	}
	unlock()
	unlockAgain, again, err := locker.TryLock(ctx)
	if err != nil || !again {
		t.Fatalf("lock after release: %v, %v", again, err)
	}
	unlockAgain()
}

func TestMigration0006KeepsExistingProductsAsOwn(t *testing.T) {
	// 0006 on rows written by 0002: source defaults to 'own' and the owner stays set.
	ctx := context.Background()
	pool := freshDatabase(t, "0006")
	me := newUser(t, pool)
	id := newID(t, pool)
	if _, err := pool.Exec(ctx, `insert into products (id, owner_id, name, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, updated_at)
values ($1::uuid, $2::uuid, 'Old', 'g', 10, 1, 1, 1, now())`, id, me); err != nil {
		t.Fatal(err)
	}
	migration, err := os.ReadFile(filepath.Join(dbDir, "migrations", "0006_products_off.sql"))
	if err != nil {
		t.Fatal(err)
	}
	if _, err := pool.Exec(ctx, string(migration)); err != nil {
		t.Fatalf("apply 0006: %v", err)
	}

	got, err := infrastructure.NewRepository(pool).Get(ctx, me, id)
	if err != nil || got.Source != domain.SourceOwn || got.OwnerID != me || got.ManualFields == nil {
		t.Errorf("product = %+v, %v", got, err)
	}
}
