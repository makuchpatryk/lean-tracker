package infrastructure_test

import (
	"context"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/account/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/kernel/userlock"
	"example.com/lean-tracker/apps/api/internal/platform/testdb"
)

const dbDir = "../../../../db"

// freshDatabase returns a pool on an empty database of the server named by TEST_DATABASE_URL with every
// migration applied; the database is dropped when the test ends, so nothing touches the local
// development data. The test is skipped when the variable is unset (testdb.URL).
func freshDatabase(t *testing.T) *pgxpool.Pool {
	t.Helper()
	return migratedDatabase(t, "")
}

// migratedDatabase is freshDatabase with prelude (when not empty) run before the migrations.
func migratedDatabase(t *testing.T, prelude string) *pgxpool.Pool {
	t.Helper()
	url := testdb.URL(t)
	ctx := context.Background()
	admin, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatalf("open admin pool: %v", err)
	}
	t.Cleanup(admin.Close)
	name := fmt.Sprintf("account_test_%d", time.Now().UnixNano())
	if _, err := admin.Exec(ctx, `create database `+name); err != nil {
		t.Fatalf("create database: %v", err)
	}
	t.Cleanup(func() { _, _ = admin.Exec(context.Background(), `drop database `+name+` with (force)`) })

	cfg, err := pgxpool.ParseConfig(url)
	if err != nil {
		t.Fatal(err)
	}
	cfg.ConnConfig.Database = name
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		t.Fatalf("open pool: %v", err)
	}
	t.Cleanup(pool.Close)

	if prelude != "" {
		exec(t, pool, prelude)
	}
	migrations, err := filepath.Glob(filepath.Join(dbDir, "migrations", "*.sql"))
	if err != nil {
		t.Fatal(err)
	}
	sort.Strings(migrations)
	for _, f := range migrations {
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

func exec(t *testing.T, pool *pgxpool.Pool, sql string, args ...any) {
	t.Helper()
	if _, err := pool.Exec(context.Background(), sql, args...); err != nil {
		t.Fatalf("%s: %v", sql, err)
	}
}

func newUser(t *testing.T, pool *pgxpool.Pool) string {
	t.Helper()
	var id string
	if err := pool.QueryRow(context.Background(), `insert into public.users (id) values (gen_random_uuid()) returning id::text`).Scan(&id); err != nil {
		t.Fatal(err)
	}
	return id
}

// seed gives the user one row in every table that holds user data, an own product included.
func seed(t *testing.T, pool *pgxpool.Pool, user string) {
	t.Helper()
	exec(t, pool, `insert into public.products (id, owner_id, name, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, is_shared, updated_at)
	  values (gen_random_uuid(), $1::uuid, 'Skyr', 'g', 63, 11, 0.2, 4, true, now())`, user)
	exec(t, pool, `insert into public.user_settings (user_id, goal_kcal, goal_protein_g, goal_fat_g, goal_carbs_g, updated_at)
	  values ($1::uuid, 2000, 100, 60, 200, now())`, user)
	exec(t, pool, `insert into public.diary_entries (id, user_id, entry_date, meal, product_name, source, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, quantity, unit, updated_at)
	  values (gen_random_uuid(), $1::uuid, '2026-12-10', 'lunch', 'Oats', 'off', 'g', 370, 13, 7, 60, 80, 'g', now())`, user)
	exec(t, pool, `insert into public.favorites (id, user_id, product_key, product_snapshot, updated_at)
	  values (gen_random_uuid(), $1::uuid, 'off:123', '{}', now())`, user)
	exec(t, pool, `insert into public.meals (user_id, id, name, position, updated_at)
	  values ($1::uuid, 'breakfast', null, 0, now())`, user)
	exec(t, pool, `insert into public.recents (user_id, product_key, product_snapshot, last_quantity, last_unit, last_used_at, updated_at)
	  values ($1::uuid, 'off:123', '{}', 100, 'g', now(), now())`, user)
}

func countRows(t *testing.T, pool *pgxpool.Pool, user string) int {
	t.Helper()
	var n int
	err := pool.QueryRow(context.Background(), `select
	  (select count(*) from public.products where owner_id = $1::uuid)
	+ (select count(*) from public.user_settings where user_id = $1::uuid)
	+ (select count(*) from public.diary_entries where user_id = $1::uuid)
	+ (select count(*) from public.favorites where user_id = $1::uuid)
	+ (select count(*) from public.recents where user_id = $1::uuid)
	+ (select count(*) from public.meals where user_id = $1::uuid)`, user).Scan(&n)
	if err != nil {
		t.Fatal(err)
	}
	return n
}

func TestDeleteAllRemovesEveryRowOfTheUserIncludingOwnProducts(t *testing.T) {
	pool := freshDatabase(t)
	user := newUser(t, pool)
	seed(t, pool, user)
	if got := countRows(t, pool, user); got != 6 {
		t.Fatalf("seeded rows = %d, want 6", got)
	}

	err := infrastructure.NewUserData(pool).DeleteAll(context.Background(), user)

	if err != nil || countRows(t, pool, user) != 0 {
		t.Fatalf("err = %v, rows left = %d, want none", err, countRows(t, pool, user))
	}
}

func TestDeleteAllLeavesOtherUsersAndOpenFoodFactsRowsAlone(t *testing.T) {
	pool := freshDatabase(t)
	user, other := newUser(t, pool), newUser(t, pool)
	seed(t, pool, user)
	seed(t, pool, other)
	exec(t, pool, `insert into public.products (id, owner_id, name, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, updated_at, source)
	  values (gen_random_uuid(), null, 'Open Food', 'g', 50, 1, 1, 1, now(), 'off')`)

	err := infrastructure.NewUserData(pool).DeleteAll(context.Background(), user)

	if err != nil {
		t.Fatalf("DeleteAll() = %v", err)
	}
	if got := countRows(t, pool, other); got != 6 {
		t.Errorf("rows of the other user = %d, want 6", got)
	}
	var off int
	if err := pool.QueryRow(context.Background(), `select count(*) from public.products where owner_id is null`).Scan(&off); err != nil || off != 1 {
		t.Errorf("Open Food Facts rows = %d err = %v, want 1", off, err)
	}
}

func TestDeleteAllWithNoRowsIsASuccess(t *testing.T) {
	pool := freshDatabase(t)
	user := newUser(t, pool)

	if err := infrastructure.NewUserData(pool).DeleteAll(context.Background(), user); err != nil {
		t.Fatalf("DeleteAll() on an empty account = %v, want nil", err)
	}
}

func deletedAt(t *testing.T, pool *pgxpool.Pool, user string) *time.Time {
	t.Helper()
	var at *time.Time
	if err := pool.QueryRow(context.Background(), `select deleted_at from public.users where id = $1::uuid`, user).Scan(&at); err != nil {
		t.Fatalf("read user row: %v", err)
	}
	return at
}

func TestDeleteAllKeepsTheUserRowAsATombstone(t *testing.T) { // AD19
	pool := freshDatabase(t)
	user := newUser(t, pool)
	seed(t, pool, user)

	if err := infrastructure.NewUserData(pool).DeleteAll(context.Background(), user); err != nil {
		t.Fatalf("DeleteAll() = %v", err)
	}

	if deletedAt(t, pool, user) == nil {
		t.Fatal("deleted_at is null, want the account marked deleted")
	}
}

func TestDeleteAllRepeatedKeepsTheFirstDeletionTime(t *testing.T) {
	pool := freshDatabase(t)
	user := newUser(t, pool)
	data := infrastructure.NewUserData(pool)
	if err := data.DeleteAll(context.Background(), user); err != nil {
		t.Fatal(err)
	}
	first := deletedAt(t, pool, user)

	err := data.DeleteAll(context.Background(), user)

	if err != nil {
		t.Fatalf("repeated DeleteAll() = %v, want nil", err)
	}
	if again := deletedAt(t, pool, user); again == nil || !again.Equal(*first) {
		t.Errorf("deleted_at = %v, want the first time %v", again, first)
	}
}

func TestDeleteAllOfAUserWithoutARowMarksTheAccountDeleted(t *testing.T) {
	pool := freshDatabase(t)
	var user string
	if err := pool.QueryRow(context.Background(), `select gen_random_uuid()::text`).Scan(&user); err != nil {
		t.Fatal(err)
	}

	if err := infrastructure.NewUserData(pool).DeleteAll(context.Background(), user); err != nil {
		t.Fatalf("DeleteAll() = %v", err)
	}

	if deletedAt(t, pool, user) == nil {
		t.Fatal("deleted_at is null, want the account marked deleted")
	}
}

// waitForLockWaiter returns once a session of the database waits for an advisory lock.
func waitForLockWaiter(t *testing.T, pool *pgxpool.Pool) {
	t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	for {
		var waiting bool
		err := pool.QueryRow(ctx, `select exists (select 1 from pg_locks l join pg_database d on d.oid = l.database
		  where d.datname = current_database() and l.locktype = 'advisory' and not l.granted)`).Scan(&waiting)
		if err != nil {
			t.Fatalf("nobody waits for the user lock: %v", err)
		}
		if waiting {
			return
		}
	}
}

func TestDeleteAllWaitsForARunningSyncAndLeavesNoneOfItsRows(t *testing.T) { // BR-016
	pool := freshDatabase(t)
	user := newUser(t, pool)
	ctx := context.Background()
	push, err := pool.Begin(ctx) // stands in for a sync push: it holds the same lock
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = push.Rollback(ctx) }()
	if _, err := push.Exec(ctx, userlock.SQL, user); err != nil {
		t.Fatal(err)
	}
	done := make(chan error, 1)
	go func() { done <- infrastructure.NewUserData(pool).DeleteAll(ctx, user) }()
	waitForLockWaiter(t, pool)

	if _, err := push.Exec(ctx, `insert into public.meals (user_id, id, name, position, updated_at)
	  values ($1::uuid, 'breakfast', null, 0, now())`, user); err != nil {
		t.Fatal(err)
	}
	if err := push.Commit(ctx); err != nil {
		t.Fatal(err)
	}

	if err := <-done; err != nil {
		t.Fatalf("DeleteAll() = %v", err)
	}
	if got := countRows(t, pool, user); got != 0 {
		t.Errorf("rows left behind the deletion = %d, want 0", got)
	}
}

func TestIsDeletedFollowsTheAccountState(t *testing.T) { // SEC3: a deleted account finishes without a fresh sign-in
	pool := freshDatabase(t)
	user := newUser(t, pool)
	data := infrastructure.NewUserData(pool)

	before, err := data.IsDeleted(context.Background(), user)
	if err != nil || before {
		t.Fatalf("live account: IsDeleted() = %v, %v; want false", before, err)
	}
	if err := data.DeleteAll(context.Background(), user); err != nil {
		t.Fatal(err)
	}

	after, err := data.IsDeleted(context.Background(), user)

	if err != nil || !after {
		t.Fatalf("deleted account: IsDeleted() = %v, %v; want true", after, err)
	}
}

func TestIsDeletedIsFalseForAUserTheRegistryHasNotSeen(t *testing.T) {
	pool := freshDatabase(t)
	var user string
	if err := pool.QueryRow(context.Background(), `select gen_random_uuid()::text`).Scan(&user); err != nil {
		t.Fatal(err)
	}

	got, err := infrastructure.NewUserData(pool).IsDeleted(context.Background(), user)

	if err != nil || got {
		t.Fatalf("IsDeleted() = %v, %v; want false, nil", got, err)
	}
}
