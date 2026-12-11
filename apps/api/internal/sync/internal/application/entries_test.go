package application_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/sync/internal/application"
	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

type fakeHistory struct {
	from, to time.Time
	after    string
	limit    int
	page     domain.EntryPage
	err      error
}

func (h *fakeHistory) EntriesInRange(_ context.Context, _ domain.Querier, _ string, from, to time.Time, after string, limit int) (domain.EntryPage, error) {
	h.from, h.to, h.after, h.limit = from, to, after, limit
	return h.page, h.err
}

func TestEntriesDelegatesToTheDiaryWithThePageLimit(t *testing.T) {
	history := &fakeHistory{page: domain.EntryPage{HasOlder: true, NextAfter: "k"}}
	uow := &fakeUOW{}
	from, to := time.Date(2026, 11, 1, 0, 0, 0, 0, time.UTC), time.Date(2026, 11, 30, 0, 0, 0, 0, time.UTC)

	page, err := application.NewEntries(uow, &fakeUsers{}, history).Execute(context.Background(), user, from, to, "prev")

	if err != nil || !page.HasOlder || page.NextAfter != "k" {
		t.Fatalf("page=%+v err=%v", page, err)
	}
	if history.limit != 500 || history.after != "prev" || !history.from.Equal(from) || !history.to.Equal(to) || uow.reads != 1 {
		t.Fatalf("history saw %+v reads=%d", history, uow.reads)
	}
}

func TestEntriesRejectsRangeEndingBeforeItStarts(t *testing.T) {
	history := &fakeHistory{}
	from := time.Date(2026, 11, 30, 0, 0, 0, 0, time.UTC)

	_, err := application.NewEntries(&fakeUOW{}, &fakeUsers{}, history).Execute(context.Background(), user, from, from.AddDate(0, 0, -1), "")

	if !errors.Is(err, domain.ErrInvalidRequest) || history.limit != 0 {
		t.Fatalf("err=%v limit=%d", err, history.limit)
	}
}

func TestEntriesPassesDiaryErrorsOn(t *testing.T) {
	history := &fakeHistory{err: domain.ErrInvalidRequest}
	day := time.Date(2026, 11, 30, 0, 0, 0, 0, time.UTC)

	_, err := application.NewEntries(&fakeUOW{}, &fakeUsers{}, history).Execute(context.Background(), user, day, day, "garbage")

	if !errors.Is(err, domain.ErrInvalidRequest) {
		t.Fatalf("err=%v", err)
	}
}

func TestEntriesOfADeletedAccountAreRefusedBeforeTheDiaryIsRead(t *testing.T) {
	history := &fakeHistory{}
	day := time.Date(2026, 11, 30, 0, 0, 0, 0, time.UTC)

	_, err := application.NewEntries(&fakeUOW{}, &fakeUsers{gone: map[string]bool{user: true}}, history).Execute(context.Background(), user, day, day, "")

	if !errors.Is(err, domain.ErrAccountGone) || history.limit != 0 {
		t.Fatalf("err=%v limit=%d, want ErrAccountGone and no diary read", err, history.limit)
	}
}
