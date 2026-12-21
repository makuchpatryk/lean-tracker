package application_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/account/internal/application"
	"example.com/lean-tracker/apps/api/internal/account/internal/domain"
)

const user = "00000000-0000-4000-8000-000000000001"

var now = time.Date(2026, 12, 19, 12, 0, 0, 0, time.UTC)

type fixedClock struct{}

func (fixedClock) Now() time.Time { return now }

// recently is a sign-in inside the window of domain.ReauthWindow.
var recently = now.Add(-time.Minute)

// journal records the calls of both fakes in order.
type journal struct{ calls []string }

type fakeData struct {
	j        *journal
	err      error
	deleted  bool  // the account is already marked deleted
	stateErr error // IsDeleted fails
}

func (f *fakeData) IsDeleted(context.Context, string) (bool, error) {
	return f.deleted, f.stateErr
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
	uc := application.NewDeleteAccount(&fakeData{j: j}, &fakeAuth{j: j}, fixedClock{})

	err := uc.Execute(context.Background(), user, recently)

	if err != nil {
		t.Fatalf("Execute() = %v", err)
	}
	if got, want := j.calls, []string{"rows:" + user, "auth:" + user}; len(got) != 2 || got[0] != want[0] || got[1] != want[1] {
		t.Fatalf("calls = %v, want %v", got, want)
	}
}

func TestAuthFailureIsAuthDeleteFailedAndKeepsTheRowsDeleted(t *testing.T) {
	j := &journal{}
	uc := application.NewDeleteAccount(&fakeData{j: j}, &fakeAuth{j: j, errs: []error{errors.New("auth is down")}}, fixedClock{})

	err := uc.Execute(context.Background(), user, recently)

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
	uc := application.NewDeleteAccount(&fakeData{j: j}, auth, fixedClock{}) // the second DeleteAll finds no rows: a success

	first := uc.Execute(context.Background(), user, recently)
	second := uc.Execute(context.Background(), user, recently)

	if !errors.Is(first, domain.ErrAuthDeleteFailed) || second != nil {
		t.Fatalf("first = %v, second = %v, want ErrAuthDeleteFailed then nil", first, second)
	}
}

func TestRowFailureStopsBeforeAuthAndIsNotAuthDeleteFailed(t *testing.T) {
	j := &journal{}
	boom := errors.New("connection reset")
	uc := application.NewDeleteAccount(&fakeData{j: j, err: boom}, &fakeAuth{j: j}, fixedClock{})

	err := uc.Execute(context.Background(), user, recently)

	if !errors.Is(err, boom) || errors.Is(err, domain.ErrAuthDeleteFailed) {
		t.Fatalf("Execute() = %v, want the row error and not ErrAuthDeleteFailed", err)
	}
	if len(j.calls) != 1 {
		t.Fatalf("calls = %v, want only the rows call: Auth must stay untouched", j.calls)
	}
}

func TestSignInExactlyAtTheWindowEdgeIsStillFresh(t *testing.T) { // SEC3
	j := &journal{}
	uc := application.NewDeleteAccount(&fakeData{j: j}, &fakeAuth{j: j}, fixedClock{})

	err := uc.Execute(context.Background(), user, now.Add(-domain.ReauthWindow))

	if err != nil {
		t.Fatalf("Execute() = %v, want a sign-in of exactly %v ago accepted", err, domain.ReauthWindow)
	}
}

func TestStaleOrMissingSignInIsRefusedAndNothingIsTouched(t *testing.T) { // SEC3, FR-016
	for name, signedInAt := range map[string]time.Time{
		"just past the window": now.Add(-domain.ReauthWindow - time.Second),
		"an hour ago":          now.Add(-time.Hour),
		"no sign-in time":      {},
	} {
		t.Run(name, func(t *testing.T) {
			j := &journal{}
			uc := application.NewDeleteAccount(&fakeData{j: j}, &fakeAuth{j: j}, fixedClock{})

			err := uc.Execute(context.Background(), user, signedInAt)

			if !errors.Is(err, domain.ErrReauthRequired) {
				t.Fatalf("Execute() = %v, want ErrReauthRequired", err)
			}
			if len(j.calls) != 0 {
				t.Fatalf("calls = %v; want neither the rows nor Auth touched", j.calls)
			}
		})
	}
}

func TestAnAccountAlreadyMarkedDeletedFinishesWithoutAFreshSignIn(t *testing.T) { // the repeat of a half-done deletion
	for name, signedInAt := range map[string]time.Time{"stale": now.Add(-24 * time.Hour), "none": {}} {
		t.Run(name, func(t *testing.T) {
			j := &journal{}
			uc := application.NewDeleteAccount(&fakeData{j: j, deleted: true}, &fakeAuth{j: j}, fixedClock{})

			err := uc.Execute(context.Background(), user, signedInAt)

			if err != nil || len(j.calls) != 2 {
				t.Fatalf("Execute() = %v calls = %v; want the deletion finished", err, j.calls)
			}
		})
	}
}

func TestFailureToReadTheAccountStateStopsBeforeAnyDeletion(t *testing.T) {
	j := &journal{}
	uc := application.NewDeleteAccount(&fakeData{j: j, stateErr: errors.New("db down")}, &fakeAuth{j: j}, fixedClock{})

	err := uc.Execute(context.Background(), user, recently)

	if err == nil || errors.Is(err, domain.ErrReauthRequired) || len(j.calls) != 0 {
		t.Fatalf("Execute() = %v calls = %v; want a plain error and nothing deleted", err, j.calls)
	}
}
