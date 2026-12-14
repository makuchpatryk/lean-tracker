package infrastructure_test

import (
	"encoding/json"
	"errors"
	"testing"

	"example.com/lean-tracker/apps/api/internal/diary/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/sync"
)

func TestMealsDecodeAcceptsValidMealAndKeepsPayload(t *testing.T) {
	payload := json.RawMessage(`{"id":"second_breakfast","position":1,"updated_at":"2026-12-10T12:00:00Z"}`)

	rec, err := infrastructure.NewMealsStore().Decode(payload)

	if err != nil || rec.Key != "second_breakfast" || rec.DeletedAt != nil || string(rec.Payload) != string(payload) {
		t.Fatalf("got %+v %v", rec, err)
	}
}

func TestMealsDecodeKeepsTombstone(t *testing.T) {
	payload := json.RawMessage(`{"id":"snack","name":"Przekąska","position":3,"updated_at":"2026-12-10T12:00:00Z","deleted_at":"2026-12-10T12:00:00Z"}`)

	rec, err := infrastructure.NewMealsStore().Decode(payload)

	if err != nil || rec.DeletedAt == nil {
		t.Fatalf("got %+v %v; want a tombstone", rec, err)
	}
}

func TestMealsDecodeRefusesInvalidMealWithItsKey(t *testing.T) {
	payload := json.RawMessage(`{"id":"lunch","name":"   ","position":2,"updated_at":"2026-12-10T12:00:00Z"}`)

	rec, err := infrastructure.NewMealsStore().Decode(payload)

	var rej *sync.Rejection
	if !errors.As(err, &rej) || rej.Code != sync.CodeValidation || rec.Key != "lunch" {
		t.Fatalf("got %+v %v; want VALIDATION_ERROR with the key", rec, err)
	}
}

func TestMealsDecodeRefusesBrokenJSONWithoutKey(t *testing.T) {
	rec, err := infrastructure.NewMealsStore().Decode(json.RawMessage(`{"id": 5`))

	var rej *sync.Rejection
	if !errors.As(err, &rej) || rej.Code != sync.CodeValidation || rec.Key != "" {
		t.Fatalf("got %+v %v", rec, err)
	}
}
