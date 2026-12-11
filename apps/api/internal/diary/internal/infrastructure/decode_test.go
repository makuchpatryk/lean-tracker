package infrastructure_test

import (
	"encoding/json"
	"errors"
	"testing"

	"example.com/lean-tracker/apps/api/internal/diary/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/sync"
)

func errorsAs(err error, target any) bool { return errors.As(err, target) }
func errorsIs(err, target error) bool     { return errors.Is(err, target) }

func TestDecodeAcceptsValidEntryAndKeepsPayload(t *testing.T) {
	payload := entryJSON("11111111-1111-4111-8111-111111111111", "2026-12-10", at, nil)

	rec, err := infrastructure.NewEntriesStore().Decode(payload)

	if err != nil || rec.Key != "11111111-1111-4111-8111-111111111111" || !rec.UpdatedAt.Equal(at) || rec.DeletedAt != nil {
		t.Fatalf("got %+v %v", rec, err)
	}
}

func TestDecodeRefusesInvalidEntryWithItsKey(t *testing.T) {
	payload := json.RawMessage(`{"id":"11111111-1111-4111-8111-111111111111","entry_date":"2026-12-10","meal":"brunch","product_name":"Oats","source":"off","base_unit":"g","kcal_per_100":1,"protein_per_100":1,"fat_per_100":1,"carbs_per_100":1,"quantity":1,"unit":"g","updated_at":"2026-12-10T12:00:00Z"}`)

	rec, err := infrastructure.NewEntriesStore().Decode(payload)

	var rej *sync.Rejection
	if !errors.As(err, &rej) || rej.Code != sync.CodeValidation || rec.Key != "11111111-1111-4111-8111-111111111111" {
		t.Fatalf("got %+v %v; want VALIDATION_ERROR with the key", rec, err)
	}
}

func TestDecodeRefusesBrokenJSONWithoutKey(t *testing.T) {
	rec, err := infrastructure.NewEntriesStore().Decode(json.RawMessage(`{"id": 5`))

	var rej *sync.Rejection
	if !errors.As(err, &rej) || rej.Code != sync.CodeValidation || rec.Key != "" {
		t.Fatalf("got %+v %v", rec, err)
	}
}

func TestDecodeRefusesMissingId(t *testing.T) {
	_, err := infrastructure.NewEntriesStore().Decode(json.RawMessage(`{"entry_date":"2026-12-10"}`))

	var rej *sync.Rejection
	if !errors.As(err, &rej) || rej.Code != sync.CodeValidation {
		t.Fatalf("got %v; want VALIDATION_ERROR", err)
	}
}

func TestDecodeRefusesEntryDateThatIsNotADay(t *testing.T) {
	for _, date := range []string{"2026-12-10T00:00:00.000", "2026-02-30", "yesterday", ""} {
		payload := entryJSON("11111111-1111-4111-8111-111111111111", date, at, nil)

		rec, err := infrastructure.NewEntriesStore().Decode(payload)

		var rej *sync.Rejection
		if !errors.As(err, &rej) || rej.Code != sync.CodeValidation || rec.Key != "11111111-1111-4111-8111-111111111111" {
			t.Errorf("entry_date %q: got %+v %v; want VALIDATION_ERROR with the key", date, rec, err)
		}
	}
}
