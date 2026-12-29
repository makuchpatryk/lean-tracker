package userregistry_test

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/gen/openapi"
	"example.com/lean-tracker/apps/api/internal/kernel/requestuser"
	"example.com/lean-tracker/apps/api/internal/platform/testdb"
	"example.com/lean-tracker/apps/api/internal/platform/userregistry"
)

// openDB connects to the migrated local Postgres named by TEST_DATABASE_URL (make db-migrate first);
// skipped when the variable is unset (testdb.URL).
func openDB(t *testing.T) *pgxpool.Pool {
	t.Helper()
	pool, err := pgxpool.New(context.Background(), testdb.URL(t))
	if err != nil {
		t.Fatalf("open pool: %v", err)
	}
	t.Cleanup(pool.Close)
	return pool
}

// newID returns a fresh user id whose public.users row is removed when the test ends.
func newID(t *testing.T, pool *pgxpool.Pool) string {
	t.Helper()
	var id string
	if err := pool.QueryRow(context.Background(), `select gen_random_uuid()::text`).Scan(&id); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _, _ = pool.Exec(context.Background(), `delete from public.users where id = $1::uuid`, id) })
	return id
}

func rowCount(t *testing.T, pool *pgxpool.Pool, id string) int {
	t.Helper()
	var n int
	if err := pool.QueryRow(context.Background(), `select count(*) from public.users where id = $1::uuid`, id).Scan(&n); err != nil {
		t.Fatal(err)
	}
	return n
}

func TestEnsureCreatesTheRowOfANewUserAndReportsItActive(t *testing.T) {
	pool := openDB(t)
	id := newID(t, pool)

	active, err := userregistry.New(pool).Ensure(context.Background(), id)

	if err != nil || !active {
		t.Fatalf("Ensure() = %v, %v, want true, nil", active, err)
	}
	if got := rowCount(t, pool, id); got != 1 {
		t.Errorf("rows = %d, want 1", got)
	}
}

// countingDB counts the statements that reach the pool.
type countingDB struct {
	*pgxpool.Pool
	reads, writes int
}

func (c *countingDB) QueryRow(ctx context.Context, sql string, args ...any) pgx.Row {
	c.reads++
	return c.Pool.QueryRow(ctx, sql, args...)
}

func (c *countingDB) Exec(ctx context.Context, sql string, args ...any) (pgconn.CommandTag, error) {
	c.writes++
	return c.Pool.Exec(ctx, sql, args...)
}

func TestEnsureOfAKnownUserIsOneReadAndNoWrite(t *testing.T) { // task 17
	pool := openDB(t)
	id := newID(t, pool)
	if _, err := userregistry.New(pool).Ensure(context.Background(), id); err != nil {
		t.Fatal(err)
	}
	db := &countingDB{Pool: pool}

	active, err := userregistry.New(db).Ensure(context.Background(), id)

	if err != nil || !active {
		t.Fatalf("Ensure() = %v, %v, want true, nil", active, err)
	}
	if db.reads != 1 || db.writes != 0 {
		t.Errorf("reads = %d, writes = %d, want 1 and 0", db.reads, db.writes)
	}
}

func TestEnsureOfAKnownUserKeepsOneRow(t *testing.T) {
	pool := openDB(t)
	id := newID(t, pool)
	registry := userregistry.New(pool)
	if _, err := registry.Ensure(context.Background(), id); err != nil {
		t.Fatal(err)
	}

	active, err := registry.Ensure(context.Background(), id)

	if err != nil || !active {
		t.Fatalf("second Ensure() = %v, %v, want true, nil", active, err)
	}
	if got := rowCount(t, pool, id); got != 1 {
		t.Errorf("rows = %d, want 1", got)
	}
}

func TestEnsureOfADeletedAccountReportsItInactiveAndKeepsTheTombstone(t *testing.T) {
	pool := openDB(t)
	id := newID(t, pool)
	if _, err := pool.Exec(context.Background(), `insert into public.users (id, deleted_at) values ($1::uuid, now())`, id); err != nil {
		t.Fatal(err)
	}

	active, err := userregistry.New(pool).Ensure(context.Background(), id)

	if err != nil || active {
		t.Fatalf("Ensure() = %v, %v, want false, nil", active, err)
	}
	var deleted bool
	if err := pool.QueryRow(context.Background(), `select deleted_at is not null from public.users where id = $1::uuid`, id).Scan(&deleted); err != nil || !deleted {
		t.Errorf("tombstone kept = %v (err %v), want true", deleted, err)
	}
}

func TestEnsureCalledAtOnceForANewUserSucceedsEveryTime(t *testing.T) {
	pool := openDB(t)
	id := newID(t, pool)
	registry := userregistry.New(pool)
	const calls = 8
	errs := make(chan error, calls)
	var wg sync.WaitGroup
	for range calls {
		wg.Go(func() {
			active, err := registry.Ensure(context.Background(), id)
			if err == nil && !active {
				err = errors.New("reported inactive")
			}
			errs <- err
		})
	}
	wg.Wait()
	close(errs)

	for err := range errs {
		if err != nil {
			t.Errorf("parallel Ensure() = %v", err)
		}
	}
	if got := rowCount(t, pool, id); got != 1 {
		t.Errorf("rows = %d, want 1", got)
	}
}

// fakeUsers answers Ensure with fixed values and counts the calls.
type fakeUsers struct {
	active bool
	err    error
	calls  int
}

func (f *fakeUsers) Ensure(context.Context, string) (bool, error) {
	f.calls++
	return f.active, f.err
}

const userID = "0b6a1d3c-6c6e-4f0e-9d5e-6f6c5d8f3a11"

func never(*http.Request) bool { return false }

// serve runs the middleware for one request and reports whether the next handler ran.
func serve(users userregistry.Users, allowDeleted func(*http.Request) bool, r *http.Request) (*httptest.ResponseRecorder, bool) {
	reached := false
	next := http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		reached = true
		w.WriteHeader(http.StatusNoContent)
	})
	rec := httptest.NewRecorder()
	userregistry.Middleware(users, allowDeleted, next).ServeHTTP(rec, r)
	return rec, reached
}

func authenticated(method, path string) *http.Request {
	ctx := requestuser.WithUserID(context.Background(), userID)
	return httptest.NewRequestWithContext(ctx, method, path, nil)
}

func errorCode(t *testing.T, rec *httptest.ResponseRecorder) openapi.ErrorCode {
	t.Helper()
	var body openapi.Error
	if err := json.NewDecoder(rec.Body).Decode(&body); err != nil {
		t.Fatalf("decode body: %v", err)
	}
	return body.Code
}

func TestMiddlewareLetsAnActiveUserThrough(t *testing.T) {
	users := &fakeUsers{active: true}

	rec, reached := serve(users, never, authenticated(http.MethodGet, "/v1/sync/pull"))

	if !reached || rec.Code != http.StatusNoContent || users.calls != 1 {
		t.Fatalf("reached = %v, status = %d, calls = %d, want true, 204, 1", reached, rec.Code, users.calls)
	}
}

func TestMiddlewareAnswersAccountDeletedForADeletedAccountOnAnyRoute(t *testing.T) { // FR-016
	for _, path := range []string{"/v1/products/search", "/v1/sync/push"} {
		rec, reached := serve(&fakeUsers{active: false}, never, authenticated(http.MethodGet, path))

		if reached || rec.Code != http.StatusUnauthorized {
			t.Fatalf("%s: reached = %v, status = %d, want false, 401", path, reached, rec.Code)
		}
		if got := errorCode(t, rec); got != openapi.ErrorCodeACCOUNTDELETED {
			t.Errorf("%s: code = %s, want ACCOUNT_DELETED", path, got)
		}
	}
}

func TestMiddlewareLetsADeletedAccountFinishItsDeletion(t *testing.T) {
	allow := func(r *http.Request) bool { return r.Method == http.MethodDelete && r.URL.Path == "/v1/account" }

	_, reached := serve(&fakeUsers{active: false}, allow, authenticated(http.MethodDelete, "/v1/account"))

	if !reached {
		t.Fatal("deleted account could not repeat its deletion")
	}
}

func TestMiddlewarePassesAPublicRouteWithoutAQuery(t *testing.T) {
	users := &fakeUsers{err: errors.New("must not be called")}

	rec, reached := serve(users, never, httptest.NewRequestWithContext(t.Context(), http.MethodGet, "/v1/health", nil))

	if !reached || rec.Code != http.StatusNoContent || users.calls != 0 {
		t.Fatalf("reached = %v, status = %d, calls = %d, want true, 204, 0", reached, rec.Code, users.calls)
	}
}

func TestMiddlewareAnswersInternalErrorNotUnauthorizedWhenTheDatabaseFails(t *testing.T) {
	rec, reached := serve(&fakeUsers{err: errors.New("connection refused")}, never, authenticated(http.MethodGet, "/v1/sync/pull"))

	if reached || rec.Code != http.StatusInternalServerError {
		t.Fatalf("reached = %v, status = %d, want false, 500", reached, rec.Code)
	}
	if got := errorCode(t, rec); got != openapi.ErrorCodeINTERNALERROR {
		t.Errorf("code = %s, want INTERNAL_ERROR", got)
	}
}
