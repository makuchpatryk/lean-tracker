package application_test

import (
	"context"
	"errors"
	"fmt"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

type pullEnv struct {
	entries, products *fakeStore
	uow               *fakeUOW
	pull              *application.Pull
}

func newPullEnv() *pullEnv {
	seq := new(int64)
	entries, products := newFakeStore(domain.Entries, seq), newFakeStore(domain.Products, seq)
	uow := &fakeUOW{stores: []*fakeStore{entries, products}}
	return &pullEnv{entries: entries, products: products, uow: uow, pull: application.NewPull(uow, &fakeUsers{}, []domain.Store{entries, products})}
}

func TestPullMergesStoresInServerSeqOrder(t *testing.T) {
	env := newPullEnv()
	env.entries.seed(user, "e1", now)  // seq 1
	env.products.seed(user, "p1", now) // seq 2
	env.entries.seed(user, "e2", now)  // seq 3

	res, err := env.pull.Execute(context.Background(), user, 0, nil)

	if err != nil || res.HasMore || res.NextCursor != 3 {
		t.Fatalf("res=%+v err=%v", res, err)
	}
	if len(res.Changes[domain.Entries]) != 2 || len(res.Changes[domain.Products]) != 1 {
		t.Fatalf("changes = %+v", res.Changes)
	}
}

func TestPullReturnsOnlyChangesAfterTheCursor(t *testing.T) {
	env := newPullEnv()
	env.entries.seed(user, "e1", now)
	env.products.seed(user, "p1", now)
	env.entries.seed(user, "e2", now)

	res, _ := env.pull.Execute(context.Background(), user, 2, nil)

	if len(res.Changes[domain.Entries]) != 1 || res.Changes[domain.Entries][0].Key != "e2" || len(res.Changes[domain.Products]) != 0 || res.NextCursor != 3 {
		t.Fatalf("res = %+v", res)
	}
}

func TestPullWithNothingNewKeepsTheCursor(t *testing.T) {
	env := newPullEnv()
	env.entries.seed(user, "e1", now)

	res, err := env.pull.Execute(context.Background(), user, 1, nil)

	if err != nil || res.NextCursor != 1 || res.HasMore || len(res.Changes) != 0 {
		t.Fatalf("res=%+v err=%v", res, err)
	}
}

func TestPullCutsThePageAtTheLimitAndSaysThereIsMore(t *testing.T) {
	env := newPullEnv()
	for i := range 300 {
		env.entries.seed(user, fmt.Sprintf("e%d", i), now)  // seq 1..300
		env.products.seed(user, fmt.Sprintf("p%d", i), now) // seq 2..301 interleaved
	}

	first, err := env.pull.Execute(context.Background(), user, 0, nil)
	if err != nil {
		t.Fatal(err)
	}
	total := len(first.Changes[domain.Entries]) + len(first.Changes[domain.Products])
	if total != 500 || !first.HasMore || first.NextCursor != 500 {
		t.Fatalf("first page: %d records, hasMore=%v, cursor=%d", total, first.HasMore, first.NextCursor)
	}

	second, _ := env.pull.Execute(context.Background(), user, first.NextCursor, nil)
	total2 := len(second.Changes[domain.Entries]) + len(second.Changes[domain.Products])
	if total2 != 100 || second.HasMore || second.NextCursor != 600 {
		t.Fatalf("second page: %d records, hasMore=%v, cursor=%d", total2, second.HasMore, second.NextCursor)
	}
}

func TestPullReportsMoreWhenOneStoreFillsItsPage(t *testing.T) {
	env := newPullEnv()
	for i := range 500 {
		env.entries.seed(user, fmt.Sprintf("e%d", i), now)
	}

	res, _ := env.pull.Execute(context.Background(), user, 0, nil)

	if len(res.Changes[domain.Entries]) != 500 || !res.HasMore {
		t.Fatalf("got %d records hasMore=%v", len(res.Changes[domain.Entries]), res.HasMore)
	}
}

func TestPullNeverMixesUsers(t *testing.T) {
	env := newPullEnv()
	env.entries.seed("someone-else", "x", now)

	res, _ := env.pull.Execute(context.Background(), user, 0, nil)

	if len(res.Changes) != 0 {
		t.Fatalf("got another user's records: %+v", res.Changes)
	}
}

func TestPullPassesEntriesFromToEveryStoreAndReadsOnOneSnapshot(t *testing.T) {
	env := newPullEnv()
	from := time.Date(2026, 12, 4, 0, 0, 0, 0, time.UTC)

	if _, err := env.pull.Execute(context.Background(), user, 0, &from); err != nil {
		t.Fatal(err)
	}

	if env.entries.lastFrom == nil || !env.entries.lastFrom.Equal(from) || env.uow.reads != 1 {
		t.Fatalf("from=%v reads=%d; want the date passed on and one snapshot", env.entries.lastFrom, env.uow.reads)
	}
}

func TestPullOfADeletedAccountIsRefusedBeforeAnyRead(t *testing.T) {
	seq := new(int64)
	entries := newFakeStore(domain.Entries, seq)
	entries.seed(user, "e1", now)
	pull := application.NewPull(&fakeUOW{stores: []*fakeStore{entries}}, &fakeUsers{gone: map[string]bool{user: true}}, []domain.Store{entries})

	res, err := pull.Execute(context.Background(), user, 0, nil)

	if !errors.Is(err, domain.ErrAccountGone) || len(res.Changes) != 0 {
		t.Fatalf("res=%+v err=%v, want ErrAccountGone and no changes", res, err)
	}
}
