package infrastructure_test

import (
	"context"
	"testing"

	"example.com/lean-tracker/apps/api/internal/sync/internal/infrastructure"
)

func TestUsersExistsTellsAKnownUserFromADeletedOne(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	var id string
	if err := pool.QueryRow(ctx, `insert into public.users (id) values (gen_random_uuid()) returning id::text`).Scan(&id); err != nil {
		t.Fatalf("insert user: %v", err)
	}
	t.Cleanup(func() { _, _ = pool.Exec(ctx, `delete from public.users where id = $1::uuid`, id) })
	q := infrastructure.NewQuerier(pool)
	users := infrastructure.NewUsers()

	before, err := users.Exists(ctx, q, id)
	if err != nil || !before {
		t.Fatalf("known user: exists=%v err=%v, want true", before, err)
	}
	// Account deletion keeps the row as a tombstone.
	if _, err := pool.Exec(ctx, `update public.users set deleted_at = now() where id = $1::uuid`, id); err != nil {
		t.Fatal(err)
	}
	after, err := users.Exists(ctx, q, id)

	if err != nil || after {
		t.Fatalf("deleted user: exists=%v err=%v, want false", after, err)
	}
}

func TestUsersExistsIsFalseForAnUnknownUser(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)

	exists, err := infrastructure.NewUsers().Exists(ctx, infrastructure.NewQuerier(pool), "7c0a4d5e-1f2b-4c3d-8e9f-0a1b2c3d4e5f")

	if err != nil || exists {
		t.Fatalf("unknown user: exists=%v err=%v, want false", exists, err)
	}
}
