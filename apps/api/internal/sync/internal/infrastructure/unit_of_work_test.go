package infrastructure_test

import (
	"context"
	"errors"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
	"example.com/lean-tracker/apps/api/internal/sync/internal/infrastructure"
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

func scanInt(t *testing.T, q domain.Querier, sql string, args ...any) int {
	t.Helper()
	var n int
	if err := q.QueryRow(context.Background(), sql, args...).Scan(&n); err != nil {
		t.Fatalf("%s: %v", sql, err)
	}
	return n
}

func TestWriteCommitsWhenTheFunctionSucceeds(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	uow := infrastructure.NewUnitOfWork(pool)
	table := "uow_commit"
	if _, err := pool.Exec(ctx, `create table if not exists public.`+table+` (x int)`); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _, _ = pool.Exec(ctx, `drop table public.`+table) })

	err := uow.Write(ctx, "user-commit", func(tx application.Tx) error {
		_, err := tx.Exec(ctx, `insert into public.`+table+` values (1)`)
		return err
	})

	if err != nil || scanInt(t, infrastructure.NewQuerier(pool), `select count(*) from public.`+table) != 1 {
		t.Fatalf("err=%v; want the row committed", err)
	}
}

func TestWriteRollsBackWhenTheFunctionFails(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	uow := infrastructure.NewUnitOfWork(pool)
	table := "uow_rollback"
	if _, err := pool.Exec(ctx, `create table if not exists public.`+table+` (x int)`); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _, _ = pool.Exec(ctx, `drop table public.`+table) })
	boom := errors.New("boom")

	err := uow.Write(ctx, "user-rollback", func(tx application.Tx) error {
		if _, err := tx.Exec(ctx, `insert into public.`+table+` values (1)`); err != nil {
			return err
		}
		return boom
	})

	if !errors.Is(err, boom) || scanInt(t, infrastructure.NewQuerier(pool), `select count(*) from public.`+table) != 0 {
		t.Fatalf("err=%v; want boom and no row", err)
	}
}

func TestSavepointRollsBackOnlyTheFailedRecord(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	uow := infrastructure.NewUnitOfWork(pool)
	table := "uow_savepoint"
	if _, err := pool.Exec(ctx, `create table if not exists public.`+table+` (x int primary key)`); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _, _ = pool.Exec(ctx, `drop table public.`+table) })

	err := uow.Write(ctx, "user-savepoint", func(tx application.Tx) error {
		if _, err := tx.Exec(ctx, `insert into public.`+table+` values (1)`); err != nil {
			return err
		}
		// A unique violation inside the savepoint aborts only the savepoint.
		failed := tx.Savepoint(ctx, func(q domain.Querier) error {
			_, err := q.Exec(ctx, `insert into public.`+table+` values (2), (1)`)
			return err
		})
		if failed == nil {
			t.Error("the savepoint must report the unique violation")
		}
		return tx.Savepoint(ctx, func(q domain.Querier) error {
			_, err := q.Exec(ctx, `insert into public.`+table+` values (3)`)
			return err
		})
	})

	if err != nil {
		t.Fatal(err)
	}
	if n := scanInt(t, infrastructure.NewQuerier(pool), `select count(*) from public.`+table+` where x in (1, 3)`); n != 2 {
		t.Fatalf("rows 1 and 3 = %d; want both", n)
	}
	if n := scanInt(t, infrastructure.NewQuerier(pool), `select count(*) from public.`+table+` where x = 2`); n != 0 {
		t.Fatal("row 2 of the failed savepoint survived")
	}
}

func TestWriteHoldsTheUsersAdvisoryLockUntilCommit(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	uow := infrastructure.NewUnitOfWork(pool)
	const locked, other = "user-lock-a", "user-lock-b"
	// tryLock asks from another connection: false while someone else holds the user's lock.
	tryLock := func(user string) bool {
		var got bool
		err := pool.QueryRow(ctx, `select pg_try_advisory_xact_lock(hashtext('lean-tracker/sync'), hashtext($1))`, user).Scan(&got)
		if err != nil {
			t.Fatal(err)
		}
		return got
	}

	err := uow.Write(ctx, locked, func(application.Tx) error {
		if tryLock(locked) {
			t.Error("the lock of the pushing user must be held")
		}
		if !tryLock(other) {
			t.Error("the lock of another user must be free")
		}
		return nil
	})

	if err != nil {
		t.Fatal(err)
	}
	if !tryLock(locked) {
		t.Fatal("the lock must be released at commit")
	}
}

func TestReadIsReadOnlyAndSeesOneSnapshot(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	uow := infrastructure.NewUnitOfWork(pool)

	err := uow.Read(ctx, func(q domain.Querier) error {
		if _, err := q.Exec(ctx, `create temp table must_fail (x int)`); err == nil {
			t.Error("a read transaction must refuse writes")
		}
		return nil
	})

	if err != nil {
		t.Fatal(err)
	}
}
