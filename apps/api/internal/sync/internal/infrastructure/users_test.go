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
	if err := pool.QueryRow(ctx, `insert into auth.users (id) values (gen_random_uuid()) returning id::text`).Scan(&id); err != nil {
		t.Fatalf("insert auth user: %v", err)
	}
	t.Cleanup(func() { _, _ = pool.Exec(ctx, `delete from auth.users where id = $1::uuid`, id) })
	q := infrastructure.NewQuerier(pool)
	users := infrastructure.NewUsers()

	before, err := users.Exists(ctx, q, id)
	if err != nil || !before {
		t.Fatalf("known user: exists=%v err=%v, want true", before, err)
	}
	if _, err := pool.Exec(ctx, `delete from auth.users where id = $1::uuid`, id); err != nil {
		t.Fatal(err)
	}
	after, err := users.Exists(ctx, q, id)

	if err != nil || after {
		t.Fatalf("deleted user: exists=%v err=%v, want false", after, err)
	}
}
