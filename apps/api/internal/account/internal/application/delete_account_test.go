package application_test

import (
	"context"
	"errors"
	"testing"

	"example.com/lean-tracker/apps/api/internal/account/internal/application"
	"example.com/lean-tracker/apps/api/internal/account/internal/domain"
)

const user = "00000000-0000-4000-8000-000000000001"

// journal records the calls of both fakes in order.
type journal struct{ calls []string }

type fakeData struct {
	j   *journal
	err error
}

func (f *fakeData) DeleteAll(_ context.Context, userID string) error {
	f.j.calls = append(f.j.calls, "rows:"+userID)
	return f.err
}

type fakeAuth struct {
	j    *journal
	errs []error // one per call; the last repeats
	n    int
}

func (f *fakeAuth) DeleteUser(_ context.Context, userID string) error {
	f.j.calls = append(f.j.calls, "auth:"+userID)
	f.n++
	if len(f.errs) == 0 {
		return nil
	}
	return f.errs[min(f.n, len(f.errs))-1]
}

func TestDeletesTheRowsBeforeTheAuthUser(t *testing.T) {
	j := &journal{}
	uc := application.NewDeleteAccount(&fakeData{j: j}, &fakeAuth{j: j})

	err := uc.Execute(context.Background(), user)

	if err != nil {
		t.Fatalf("Execute() = %v", err)
	}
	if got, want := j.calls, []string{"rows:" + user, "auth:" + user}; len(got) != 2 || got[0] != want[0] || got[1] != want[1] {
		t.Fatalf("calls = %v, want %v", got, want)
	}
}

func TestAuthFailureIsAuthDeleteFailedAndKeepsTheRowsDeleted(t *testing.T) {
	j := &journal{}
	uc := application.NewDeleteAccount(&fakeData{j: j}, &fakeAuth{j: j, errs: []error{errors.New("auth is down")}})

	err := uc.Execute(context.Background(), user)

	if !errors.Is(err, domain.ErrAuthDeleteFailed) {
		t.Fatalf("Execute() = %v, want ErrAuthDeleteFailed", err)
	}
	if len(j.calls) != 2 {
		t.Fatalf("calls = %v, want rows then auth", j.calls)
	}
}

func TestRepeatAfterAnAuthFailureFinishesTheDeletion(t *testing.T) {
	j := &journal{}
	auth := &fakeAuth{j: j, errs: []error{errors.New("auth is down"), nil}}
	uc := application.NewDeleteAccount(&fakeData{j: j}, auth) // the second DeleteAll finds no rows: a success

	first := uc.Execute(context.Background(), user)
	second := uc.Execute(context.Background(), user)

	if !errors.Is(first, domain.ErrAuthDeleteFailed) || second != nil {
		t.Fatalf("first = %v, second = %v, want ErrAuthDeleteFailed then nil", first, second)
	}
}

func TestRowFailureStopsBeforeAuthAndIsNotAuthDeleteFailed(t *testing.T) {
	j := &journal{}
	boom := errors.New("connection reset")
	uc := application.NewDeleteAccount(&fakeData{j: j, err: boom}, &fakeAuth{j: j})

	err := uc.Execute(context.Background(), user)

	if !errors.Is(err, boom) || errors.Is(err, domain.ErrAuthDeleteFailed) {
		t.Fatalf("Execute() = %v, want the row error and not ErrAuthDeleteFailed", err)
	}
	if len(j.calls) != 1 {
		t.Fatalf("calls = %v, want only the rows call: Auth must stay untouched", j.calls)
	}
}
