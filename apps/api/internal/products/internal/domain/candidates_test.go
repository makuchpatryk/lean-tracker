package domain_test

import (
	"testing"

	"example.com/lean-tracker/apps/api/internal/products/internal/domain"
)

func TestOrderCandidates(t *testing.T) {
	// Q16, FR-005: own product of the caller, then shared, then OFF; shared products keep their order.
	const me = "user-me"
	off := domain.Product{ID: "off", Source: domain.SourceOff}
	sharedA := domain.Product{ID: "shared-a", Source: domain.SourceOwn, OwnerID: "u1", IsShared: true}
	sharedB := domain.Product{ID: "shared-b", Source: domain.SourceOwn, OwnerID: "u2", IsShared: true}
	mine := domain.Product{ID: "mine", Source: domain.SourceOwn, OwnerID: me}

	got := domain.OrderCandidates([]domain.Product{off, sharedA, sharedB, mine}, me)

	want := []string{"mine", "shared-a", "shared-b", "off"}
	if len(got) != len(want) {
		t.Fatalf("got %d candidates, want %d", len(got), len(want))
	}
	for i, id := range want {
		if got[i].ID != id {
			t.Errorf("position %d = %s, want %s", i, got[i].ID, id)
		}
	}
}

func TestOrderCandidatesDoesNotChangeInput(t *testing.T) {
	in := []domain.Product{{ID: "off", Source: domain.SourceOff}, {ID: "mine", Source: domain.SourceOwn, OwnerID: "me"}}
	domain.OrderCandidates(in, "me")
	if in[0].ID != "off" {
		t.Error("input slice was reordered")
	}
}
