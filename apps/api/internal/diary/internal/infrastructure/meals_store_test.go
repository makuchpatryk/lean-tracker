package infrastructure_test

import (
	"context"
	"testing"

	"example.com/lean-tracker/apps/api/internal/diary/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/sync"
)

func TestMealsCountIncludesTombstonesAndNeverOtherUsersRows(t *testing.T) {
	ctx := context.Background()
	pool := openDB(t)
	store := infrastructure.NewMealsStore()
	me, other := newUser(t, pool), newUser(t, pool)
	for _, row := range []struct {
		user, id string
		deleted  bool
	}{{me, "lunch", false}, {me, "dinner", true}, {other, "lunch", false}} {
		deletedAt := any(nil)
		if row.deleted {
			deletedAt = at
		}
		if _, err := pool.Exec(ctx, `insert into public.meals (user_id, id, name, position, updated_at, deleted_at, server_seq)
values ($1::uuid, $2, null, 0, $3, $4, nextval('public.sync_seq'))`, row.user, row.id, at, deletedAt); err != nil {
			t.Fatalf("insert meal: %v", err)
		}
	}

	got, err := store.Count(ctx, sync.NewQuerier(pool), me)

	if err != nil || got != 2 {
		t.Fatalf("Count = %d, %v; want 2 (one live, one tombstone)", got, err)
	}
}
