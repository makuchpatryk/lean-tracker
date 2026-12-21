package infrastructure_test

import (
	"context"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/platform/testdb"
	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
	"example.com/lean-tracker/apps/api/internal/products/internal/infrastructure"
)

const dbDir = "../../../../db"

// freshDatabase returns a pool on an empty database of the server named by TEST_DATABASE_URL, with the
// migrations before stopBefore (all when empty) applied. Applying them takes
// about a second, so each stopBefore is applied once to a template database and every test gets a copy
// of it (create database ... template). The test is skipped when the variable is unset, so a plain
// `make test` stays database-free. The copy is dropped when the test ends and the templates when the
// package's tests end, so nothing touches the local development database.
func freshDatabase(t *testing.T, stopBefore string) *pgxpool.Pool {
	t.Helper()
	url := testdb.URL(t)
	ctx := context.Background()
	template := migratedTemplate(t, url, stopBefore)

	name := fmt.Sprintf("products_test_%d", time.Now().UnixNano())
	if _, err := templates.admin.Exec(ctx, `create database `+name+` template `+template); err != nil {
		t.Fatalf("create database: %v", err)
	}
	t.Cleanup(func() { _, _ = templates.admin.Exec(context.Background(), `drop database `+name+` with (force)`) })
	return openPool(t, url, name)
}

// templates holds the migrated template databases of this test run. admin is a pool on the server's
// own database; it creates and drops the databases.
var templates struct {
	sync.Mutex
	admin *pgxpool.Pool
	names map[string]string // stopBefore -> template database name, once it is migrated
	all   []string          // every template created, to drop at the end
}

// migratedTemplate builds, once per stopBefore, a database with the migrations before
// stopBefore applied, and returns its name.
func migratedTemplate(t *testing.T, url, stopBefore string) string {
	t.Helper()
	templates.Lock()
	defer templates.Unlock()
	if name, ok := templates.names[stopBefore]; ok {
		return name
	}
	ctx := context.Background()
	if templates.admin == nil {
		admin, err := pgxpool.New(ctx, url)
		if err != nil {
			t.Fatalf("open admin pool: %v", err)
		}
		templates.admin = admin
		templates.names = map[string]string{}
	}
	name := fmt.Sprintf("products_tpl_%d", time.Now().UnixNano())
	if _, err := templates.admin.Exec(ctx, `create database `+name); err != nil {
		t.Fatalf("create template database: %v", err)
	}
	templates.all = append(templates.all, name)

	pool := openPool(t, url, name)
	var files []string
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
	// A database cannot be copied while anything is connected to it.
	pool.Close()
	templates.names[stopBefore] = name
	return name
}

// openPool opens a pool on database name of the server in url and closes it when the test ends.
func openPool(t *testing.T, url, name string) *pgxpool.Pool {
	t.Helper()
	cfg, err := pgxpool.ParseConfig(url)
	if err != nil {
		t.Fatalf("parse url: %v", err)
	}
	cfg.ConnConfig.Database = name
	pool, err := pgxpool.NewWithConfig(context.Background(), cfg)
	if err != nil {
		t.Fatalf("open pool: %v", err)
	}
	t.Cleanup(pool.Close)
	return pool
}

// TestMain drops the template databases after the last test.
func TestMain(m *testing.M) {
	code := m.Run()
	if templates.admin != nil {
		for _, name := range templates.all {
			_, _ = templates.admin.Exec(context.Background(), `drop database `+name+` with (force)`)
		}
		templates.admin.Close()
	}
	os.Exit(code)
}

func newUser(t *testing.T, pool *pgxpool.Pool) string {
	t.Helper()
	var id string
	if err := pool.QueryRow(context.Background(), `insert into public.users (id) values (gen_random_uuid()) returning id::text`).Scan(&id); err != nil {
		t.Fatalf("insert user: %v", err)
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

// mustCreate seeds an own product by SQL; the app writes own products only through sync.
func mustCreate(t *testing.T, pool *pgxpool.Pool, p domain.Product) {
	t.Helper()
	_, err := pool.Exec(context.Background(), `insert into products
  (id, source, owner_id, name, brand, barcode, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100,
   serving_size, is_shared, manual_fields, updated_at)
values ($1::uuid, 'own', $2::uuid, $3, null, nullif($4, ''), $5, $6, $7, $8, $9, $10, $11, '[]', $12)`,
		p.ID, p.OwnerID, p.Fields.Name, p.Fields.Barcode, string(p.Fields.BaseUnit), p.Fields.Kcal, p.Fields.Protein,
		p.Fields.Fat, p.Fields.Carbs, p.Fields.ServingSize, p.IsShared, p.UpdatedAt)
	if err != nil {
		t.Fatalf("create %s: %v", p.Fields.Name, err)
	}
}

// mustMarkDeleted marks a seeded product deleted, as sync does when the author deletes it.
func mustMarkDeleted(t *testing.T, pool *pgxpool.Pool, id string, at time.Time) {
	t.Helper()
	if _, err := pool.Exec(context.Background(), `update products set deleted_at = $2 where id = $1::uuid`, id, at); err != nil {
		t.Fatalf("mark %s deleted: %v", id, err)
	}
}

// mustInsertOFFRow writes a legacy Open Food Facts row by SQL, as the import before migration 0009 did, and
// returns its id. The API no longer writes such rows; tests use one to prove that sync never touches it.
func mustInsertOFFRow(t *testing.T, pool *pgxpool.Pool, name, barcode string) string {
	t.Helper()
	id := domain.OFFID(barcode)
	_, err := pool.Exec(context.Background(), `insert into products
  (id, source, owner_id, name, barcode, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, updated_at)
values ($1::uuid, 'off', null, $2, $3, 'g', 10, 1, 1, 1, now())`, id, name, barcode)
	if err != nil {
		t.Fatalf("insert OFF row %s: %v", name, err)
	}
	return id
}

// ownRow reads name and source of a product row by id, whoever may see it.
func ownRow(t *testing.T, pool *pgxpool.Pool, id string) (name, source string) {
	t.Helper()
	if err := pool.QueryRow(context.Background(), `select name, source from products where id = $1::uuid`, id).Scan(&name, &source); err != nil {
		t.Fatalf("read product %s: %v", id, err)
	}
	return name, source
}

func names(ps []domain.Product) []string {
	out := make([]string, len(ps))
	for i, p := range ps {
		out[i] = p.Fields.Name
	}
	return out
}

func TestSearchOrdersOwnThenSharedAndMatchesSubstrings(t *testing.T) {
	// FR-006, Q9: own, then shared; ILIKE finds a substring in any case.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, other := newUser(t, pool), newUser(t, pool)
	mustCreate(t, pool, own(newID(t, pool), other, "Skyr shared", "", true))
	mustCreate(t, pool, own(newID(t, pool), me, "Skyr mine", "", false))
	mustCreate(t, pool, own(newID(t, pool), other, "Skyr private", "", false))

	got, err := repo.Search(ctx, me, "KYR")
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"Skyr mine", "Skyr shared"}
	if strings.Join(names(got), "|") != strings.Join(want, "|") {
		t.Errorf("results = %v, want %v", names(got), want)
	}
}

func TestSearchTreatsWildcardsLiterally(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me := newUser(t, pool)
	mustCreate(t, pool, own(newID(t, pool), me, "Skyr", "", false))
	mustCreate(t, pool, own(newID(t, pool), me, "100% juice", "", false))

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
		mustCreate(t, pool, own(newID(t, pool), me, fmt.Sprintf("Bar %02d", i), "", false))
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
	// BR-001, BR-009: another user's private product is not found by search or barcode.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, other := newUser(t, pool), newUser(t, pool)
	secret := own(newID(t, pool), other, "Secret recipe", "12345678", false)
	mustCreate(t, pool, secret)

	if got, err := repo.Search(ctx, me, "secret"); err != nil || len(got) != 0 {
		t.Errorf("search: %v, %v, want nothing", names(got), err)
	}
	if got, err := repo.ByBarcode(ctx, me, "12345678"); err != nil || len(got) != 0 {
		t.Errorf("barcode: %v, %v, want nothing", names(got), err)
	}
	if got, err := repo.Search(ctx, other, "secret"); err != nil || len(got) != 1 {
		t.Errorf("the author must find it: %v, %v", names(got), err)
	}
}

func TestSharedProductDisappearsWhenUnshared(t *testing.T) {
	// BR-009: is_shared false removes the product from other users' results.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, author := newUser(t, pool), newUser(t, pool)
	p := own(newID(t, pool), author, "Shared skyr", "", true)
	mustCreate(t, pool, p)
	if got, _ := repo.Search(ctx, me, "shared"); len(got) != 1 {
		t.Fatalf("shared product must be found, got %v", names(got))
	}

	if _, err := pool.Exec(ctx, `update products set is_shared = false where id = $1::uuid`, p.ID); err != nil {
		t.Fatal(err)
	}
	if got, _ := repo.Search(ctx, me, "shared"); len(got) != 0 {
		t.Errorf("unshared product must not be found, got %v", names(got))
	}
}

func TestByBarcodeReturnsOwnAndSharedCandidates(t *testing.T) {
	// Q16: two shared products with one barcode both come back, beside own.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, u1, u2 := newUser(t, pool), newUser(t, pool), newUser(t, pool)
	mustCreate(t, pool, own(newID(t, pool), u1, "Shared 1", "12345678", true))
	mustCreate(t, pool, own(newID(t, pool), u2, "Shared 2", "12345678", true))
	mustCreate(t, pool, own(newID(t, pool), me, "Mine", "12345678", false))

	got, err := repo.ByBarcode(ctx, me, "12345678")
	if err != nil {
		t.Fatal(err)
	}
	gotNames := names(got)
	sort.Strings(gotNames)
	if strings.Join(gotNames, "|") != "Mine|Shared 1|Shared 2" {
		t.Errorf("candidates = %v", gotNames)
	}
}

func TestDeletedOwnProductIsNotSearched(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	repo := infrastructure.NewRepository(pool)
	me, other := newUser(t, pool), newUser(t, pool)
	p := own(newID(t, pool), me, "Mine", "12345678", true)
	mustCreate(t, pool, p)
	mustMarkDeleted(t, pool, p.ID, now)

	if got, _ := repo.Search(ctx, other, "mine"); len(got) != 0 {
		t.Errorf("deleted product must not be searched, got %v", names(got))
	}
	if got, _ := repo.ByBarcode(ctx, other, "12345678"); len(got) != 0 {
		t.Errorf("deleted product must not be found by barcode, got %v", names(got))
	}
}

func TestSearchTimeoutReturnsEmptyList(t *testing.T) {
	// Q26: past statement_timeout the answer is an empty list, not an error.
	ctx := context.Background()
	pool := freshDatabase(t, "")
	me := newUser(t, pool)
	if _, err := pool.Exec(ctx, `insert into products (id, source, owner_id, name, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, updated_at)
select gen_random_uuid(), 'own', $1::uuid, 'product ' || g || ' ab', 'g', 1, 0, 0, 0, now() from generate_series(1, 300000) g`, me); err != nil {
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

	var source, owner, manual string
	if err := pool.QueryRow(ctx, `select source, owner_id::text, manual_fields::text from products where id = $1::uuid`, id).Scan(&source, &owner, &manual); err != nil {
		t.Fatal(err)
	}
	if source != "own" || owner != me || manual != "[]" {
		t.Errorf("product = %q %q %q", source, owner, manual)
	}
}
