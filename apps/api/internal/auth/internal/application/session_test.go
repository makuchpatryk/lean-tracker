package application_test

import (
	"context"
	"errors"
	"testing"

	"example.com/lean-tracker/apps/api/internal/auth/internal/application"
	"example.com/lean-tracker/apps/api/internal/auth/internal/domain"
)

func TestRefreshEndsTheSessionOnlyOnAClearRefusal(t *testing.T) { // analysis Q8
	for _, tc := range []struct {
		name          string
		answer, want  error
		sessionIsOver bool
	}{
		{"token spent", domain.ErrSessionEnded, domain.ErrSessionEnded, true},
		{"token not readable", domain.ErrRejected, domain.ErrSessionEnded, true},
		{"provider down", domain.ErrUnavailable, domain.ErrUnavailable, false},
		{"too many calls", domain.ErrRateLimited, domain.ErrRateLimited, false},
		{"user deleted", domain.ErrAccountGone, domain.ErrAccountGone, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			_, err := application.NewRefresh(&fakeProvider{err: tc.answer}).Execute(context.Background(), clientIP, "token")

			if !errors.Is(err, tc.want) || errors.Is(err, domain.ErrSessionEnded) != tc.sessionIsOver {
				t.Fatalf("err = %v, want %v", err, tc.want)
			}
		})
	}
}

func TestSignOutOfASessionThatIsGoneIsASuccess(t *testing.T) {
	for _, gone := range []error{nil, domain.ErrSessionEnded, domain.ErrAccountGone, domain.ErrRejected} {
		if err := application.NewSignOut(&fakeProvider{err: gone}).Execute(context.Background(), clientIP, "token"); err != nil {
			t.Errorf("provider answered %v: err = %v, want nil", gone, err)
		}
	}
	err := application.NewSignOut(&fakeProvider{err: domain.ErrUnavailable}).Execute(context.Background(), clientIP, "token")
	if !errors.Is(err, domain.ErrUnavailable) {
		t.Errorf("provider down: err = %v, want ErrUnavailable", err)
	}
}
