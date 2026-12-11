package domain_test

import (
	"errors"
	"testing"
	"time"

	"example.com/lean-tracker/apps/api/internal/sync/internal/domain"
)

var now = time.Date(2026, 12, 10, 12, 0, 0, 123456789, time.UTC)

func TestClampKeepsPastTimeAndTruncatesToMicroseconds(t *testing.T) {
	in := time.Date(2026, 12, 10, 11, 0, 0, 123456789, time.UTC)

	got, clamped := domain.Clamp(in, now)

	want := time.Date(2026, 12, 10, 11, 0, 0, 123456000, time.UTC)
	if clamped || !got.Equal(want) {
		t.Fatalf("got %v clamped=%v; want %v unclamped", got, clamped, want)
	}
}

func TestClampMovesFutureTimeBackToNow(t *testing.T) {
	future := now.Add(48 * time.Hour)

	got, clamped := domain.Clamp(future, now)

	want := time.Date(2026, 12, 10, 12, 0, 0, 123456000, time.UTC)
	if !clamped || !got.Equal(want) {
		t.Fatalf("got %v clamped=%v; want %v clamped", got, clamped, want)
	}
}

func TestClampConvertsToUTC(t *testing.T) {
	warsaw := time.FixedZone("CET", 3600)
	in := time.Date(2026, 12, 10, 12, 0, 0, 0, warsaw) // 11:00 UTC

	got, _ := domain.Clamp(in, now)

	if got.Location() != time.UTC || got.Hour() != 11 {
		t.Fatalf("got %v; want 11:00 UTC", got)
	}
}

func TestClampPtrKeepsNilAndClampsFuture(t *testing.T) {
	if got, changed := domain.ClampPtr(nil, now); got != nil || changed {
		t.Fatalf("nil tombstone: got %v changed=%v", got, changed)
	}
	future := now.Add(time.Hour)
	got, changed := domain.ClampPtr(&future, now)
	if !changed || got.After(now) {
		t.Fatalf("future tombstone: got %v changed=%v", got, changed)
	}
}

func TestResolve(t *testing.T) {
	stored := now
	older, newer := now.Add(-time.Second), now.Add(time.Second)
	tests := []struct {
		name     string
		incoming time.Time
		stored   *time.Time
		want     domain.Decision
	}{
		{"no stored record is applied", now, nil, domain.Apply},
		{"newer incoming wins", newer, &stored, domain.Apply},
		{"older incoming loses", older, &stored, domain.KeepServer},
		{"same timestamp changes nothing", now, &stored, domain.Unchanged},
		{"one microsecond later wins", now.Add(time.Microsecond), &stored, domain.Apply},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := domain.Resolve(tc.incoming, tc.stored); got != tc.want {
				t.Fatalf("got %v; want %v", got, tc.want)
			}
		})
	}
}

// A later edit with deleted_at = nil brings back a record deleted earlier: Resolve looks only at
// updated_at, never at the tombstone.
func TestResolveIgnoresTombstonesSoLaterEditRestoresRecord(t *testing.T) {
	deletedAt := now
	storedUpdatedAt := deletedAt // the delete stamped updated_at too
	edit := now.Add(time.Minute)

	if got := domain.Resolve(edit, &storedUpdatedAt); got != domain.Apply {
		t.Fatalf("got %v; want Apply", got)
	}
}

func TestClassify(t *testing.T) {
	tests := []struct {
		name     string
		decision domain.Decision
		clamped  bool
		want     domain.Outcome
	}{
		{"applied is accepted", domain.Apply, false, domain.Outcome{}},
		{"applied with clamped time returns the server version", domain.Apply, true, domain.Outcome{SendVersion: true}},
		{"lost conflict returns the server version", domain.KeepServer, false, domain.Outcome{SendVersion: true}},
		{"tie is accepted without a version", domain.Unchanged, false, domain.Outcome{}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := domain.Classify(tc.decision, tc.clamped); got != tc.want {
				t.Fatalf("got %+v; want %+v", got, tc.want)
			}
		})
	}
}

func TestRejectedSendsVersionOnlyWhenRecordExistsAndIsNotForbidden(t *testing.T) {
	tests := []struct {
		name   string
		code   domain.RejectionCode
		exists bool
		want   domain.Outcome
	}{
		{"validation without server record", domain.CodeValidation, false, domain.Outcome{Rejected: domain.CodeValidation}},
		{"validation with server record", domain.CodeValidation, true, domain.Outcome{Rejected: domain.CodeValidation, SendVersion: true}},
		{"duplicate barcode with server record", domain.CodeDuplicateBarcode, true, domain.Outcome{Rejected: domain.CodeDuplicateBarcode, SendVersion: true}},
		{"duplicate barcode without server record", domain.CodeDuplicateBarcode, false, domain.Outcome{Rejected: domain.CodeDuplicateBarcode}},
		{"forbidden never leaks a version", domain.CodeForbidden, true, domain.Outcome{Rejected: domain.CodeForbidden}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := domain.Rejected(tc.code, tc.exists); got != tc.want {
				t.Fatalf("got %+v; want %+v", got, tc.want)
			}
		})
	}
}

func TestRejectionOfFindsWrappedRejection(t *testing.T) {
	err := errors.Join(errors.New("context"), domain.Reject(domain.CodeForbidden, "not yours"))

	r, ok := domain.RejectionOf(err)

	if !ok || r.Code != domain.CodeForbidden {
		t.Fatalf("got %v %v; want FORBIDDEN", r, ok)
	}
	if _, ok := domain.RejectionOf(errors.New("plain")); ok {
		t.Fatal("a plain error is not a rejection")
	}
}
