package infrastructure_test

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"example.com/lean-tracker/apps/api/internal/products/internal/infrastructure"
	"example.com/lean-tracker/apps/api/internal/sync"
)

var at = time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)

func ownJSON(id, name, barcode string, updated time.Time, deleted *time.Time) json.RawMessage {
	m := map[string]any{
		"id": id, "name": name, "base_unit": "g", "kcal_per_100": 63, "protein_per_100": 11, "fat_per_100": 0.2,
		"carbs_per_100": 4, "is_shared": false, "updated_at": updated.Format(time.RFC3339Nano),
	}
	if barcode != "" {
		m["barcode"] = barcode
	}
	if deleted != nil {
		m["deleted_at"] = deleted.Format(time.RFC3339Nano)
	}
	b, _ := json.Marshal(m)
	return b
}

func favoriteJSON(id, key string, updated time.Time, deleted *time.Time) json.RawMessage {
	m := map[string]any{"id": id, "product_key": key, "product_snapshot": map[string]any{"name": "Skyr"}, "updated_at": updated.Format(time.RFC3339Nano)}
	if deleted != nil {
		m["deleted_at"] = deleted.Format(time.RFC3339Nano)
	}
	b, _ := json.Marshal(m)
	return b
}

func recentJSON(key string, used time.Time) json.RawMessage {
	b, _ := json.Marshal(map[string]any{
		"product_key": key, "product_snapshot": map[string]any{"name": "Skyr"}, "last_quantity": 150, "last_unit": "g",
		"last_used_at": used.Format(time.RFC3339Nano),
	})
	return b
}

func putRecord(t *testing.T, pool *pgxpool.Pool, store sync.Store, user string, payload json.RawMessage) error {
	t.Helper()
	rec, err := store.Decode(payload)
	if err != nil {
		t.Fatalf("decode: %v", err)
	}
	return store.Put(context.Background(), sync.NewQuerier(pool), user, rec)
}

func wantRejection(t *testing.T, err error, code sync.RejectionCode) {
	t.Helper()
	var rej *sync.Rejection
	if !errors.As(err, &rej) || rej.Code != code {
		t.Fatalf("got %v; want rejection %s", err, code)
	}
}

func TestOwnProductsPutAndStoredRoundTrip(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewOwnProductsStore()
	user, id := newUser(t, pool), newID(t, pool)

	if err := putRecord(t, pool, store, user, ownJSON(id, "Skyr", "12345678", at, nil)); err != nil {
		t.Fatal(err)
	}

	got, err := store.Stored(ctx, sync.NewQuerier(pool), user, []string{id})
	if err != nil || len(got) != 1 || !got[id].UpdatedAt.Equal(at) {
		t.Fatalf("got %v %v", got, err)
	}
	var wire map[string]any
	_ = json.Unmarshal(got[id].Payload, &wire)
	if wire["name"] != "Skyr" || wire["barcode"] != "12345678" || wire["is_shared"] != false {
		t.Fatalf("payload = %v", wire)
	}
}

func TestOwnProductsPutRefusesIdOfAnotherUsersProduct(t *testing.T) {
	pool := freshDatabase(t, "")
	store := infrastructure.NewOwnProductsStore()
	owner, intruder, id := newUser(t, pool), newUser(t, pool), newID(t, pool)
	if err := putRecord(t, pool, store, owner, ownJSON(id, "Skyr", "", at, nil)); err != nil {
		t.Fatal(err)
	}

	err := putRecord(t, pool, store, intruder, ownJSON(id, "Hijacked", "", at.Add(time.Hour), nil))

	wantRejection(t, err, sync.CodeForbidden)
	if name, _ := ownRow(t, pool, id); name != "Skyr" {
		t.Fatalf("row changed to %q", name)
	}
}

func TestOwnProductsPutRefusesIdOfAnOFFProduct(t *testing.T) {
	pool := freshDatabase(t, "")
	store := infrastructure.NewOwnProductsStore()
	user := newUser(t, pool)
	offID := mustInsertOFFRow(t, pool, "Cola", "5900000000001")

	err := putRecord(t, pool, store, user, ownJSON(offID, "Mine now", "", at, nil))

	wantRejection(t, err, sync.CodeForbidden)
	if name, source := ownRow(t, pool, offID); name != "Cola" || source != "off" {
		t.Fatalf("OFF row changed: %q %q", name, source)
	}
}

func TestOwnProductsDuplicateBarcodeOfTheSameOwnerIsRejectedButDeletedOnesDoNotCount(t *testing.T) {
	pool := freshDatabase(t, "")
	store := infrastructure.NewOwnProductsStore()
	me, other := newUser(t, pool), newUser(t, pool)
	first := newID(t, pool)
	if err := putRecord(t, pool, store, me, ownJSON(first, "First", "12345678", at, nil)); err != nil {
		t.Fatal(err)
	}

	wantRejection(t, putRecord(t, pool, store, me, ownJSON(newID(t, pool), "Second", "12345678", at, nil)), sync.CodeDuplicateBarcode)
	if err := putRecord(t, pool, store, other, ownJSON(newID(t, pool), "Theirs", "12345678", at, nil)); err != nil {
		t.Fatalf("another owner may use the barcode: %v", err)
	}
	deleted := at.Add(time.Minute)
	if err := putRecord(t, pool, store, me, ownJSON(first, "First", "12345678", deleted, &deleted)); err != nil {
		t.Fatal(err)
	}
	if err := putRecord(t, pool, store, me, ownJSON(newID(t, pool), "Reused", "12345678", at, nil)); err != nil {
		t.Fatalf("barcode of a deleted product is free again: %v", err)
	}
}

func TestOwnProductsChangesListsOnlyOwnRowsOfTheUserWithTombstones(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewOwnProductsStore()
	me, other := newUser(t, pool), newUser(t, pool)
	mine, theirs, gone := newID(t, pool), newID(t, pool), newID(t, pool)
	mustInsertOFFRow(t, pool, "Cola", "5900000000001")
	deleted := at
	for _, step := range []struct {
		user    string
		payload json.RawMessage
	}{
		{me, ownJSON(mine, "Mine", "", at, nil)},
		{other, ownJSON(theirs, "Theirs", "", at, nil)},
		{me, ownJSON(gone, "Gone", "", at, &deleted)},
	} {
		if err := putRecord(t, pool, store, step.user, step.payload); err != nil {
			t.Fatal(err)
		}
	}

	got, err := store.Changes(ctx, sync.NewQuerier(pool), me, 0, 10, nil)

	if err != nil || len(got) != 2 || got[0].Record.Key != mine || got[1].Record.Key != gone || got[1].Record.DeletedAt == nil || got[0].Seq >= got[1].Seq {
		t.Fatalf("got %+v %v", got, err)
	}
}

func TestOwnProductsDecodeRefusesInvalidProducts(t *testing.T) {
	store := infrastructure.NewOwnProductsStore()
	id := "11111111-1111-4111-8111-111111111111"
	tests := map[string]json.RawMessage{
		"empty name":      ownJSON(id, "", "", at, nil),
		"short barcode":   ownJSON(id, "Skyr", "123", at, nil),
		"not json":        json.RawMessage(`[`),
		"no id":           json.RawMessage(`{"name":"x"}`),
		"missing updated": json.RawMessage(`{"id":"` + id + `","name":"Skyr","base_unit":"g","kcal_per_100":1,"protein_per_100":1,"fat_per_100":1,"carbs_per_100":1,"is_shared":false}`),
	}
	for name, payload := range tests {
		t.Run(name, func(t *testing.T) {
			_, err := store.Decode(payload)
			wantRejection(t, err, sync.CodeValidation)
		})
	}
}

func TestFavoritesAreIdentifiedByProductKeyNotId(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewFavoritesStore()
	user := newUser(t, pool)
	idA, idB := newID(t, pool), newID(t, pool)
	const key = "off:5900000000000"

	if err := putRecord(t, pool, store, user, favoriteJSON(idA, key, at, nil)); err != nil {
		t.Fatal(err)
	}
	if err := putRecord(t, pool, store, user, favoriteJSON(idB, key, at.Add(time.Minute), nil)); err != nil {
		t.Fatalf("same key from another device: %v", err)
	}

	var rows int
	if err := pool.QueryRow(ctx, `select count(*) from favorites where user_id = $1::uuid`, user).Scan(&rows); err != nil || rows != 1 {
		t.Fatalf("rows = %d, %v; want one per key", rows, err)
	}
	got, _ := store.Stored(ctx, sync.NewQuerier(pool), user, []string{key})
	if !got[key].UpdatedAt.Equal(at.Add(time.Minute)) {
		t.Fatalf("stored = %+v", got[key])
	}
}

func TestFavoriteTombstoneThenLaterAddRestoresTheSameRow(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewFavoritesStore()
	user, id := newUser(t, pool), newID(t, pool)
	const key = "own:11111111-1111-4111-8111-111111111111"
	deleted := at
	if err := putRecord(t, pool, store, user, favoriteJSON(id, key, at, &deleted)); err != nil {
		t.Fatal(err)
	}

	if err := putRecord(t, pool, store, user, favoriteJSON(id, key, at.Add(time.Hour), nil)); err != nil {
		t.Fatal(err)
	}

	got, err := store.Changes(ctx, sync.NewQuerier(pool), user, 0, 10, nil)
	if err != nil || len(got) != 1 || got[0].Record.DeletedAt != nil {
		t.Fatalf("got %+v %v; want one live favorite", got, err)
	}
}

func TestFavoritesPutRefusesAnIdUsedByAnotherUser(t *testing.T) {
	pool := freshDatabase(t, "")
	store := infrastructure.NewFavoritesStore()
	owner, intruder, id := newUser(t, pool), newUser(t, pool), newID(t, pool)
	if err := putRecord(t, pool, store, owner, favoriteJSON(id, "off:5900000000000", at, nil)); err != nil {
		t.Fatal(err)
	}

	err := putRecord(t, pool, store, intruder, favoriteJSON(id, "off:5900000000999", at, nil))

	wantRejection(t, err, sync.CodeForbidden)
}

func TestFavoritesDecodeRefusesBadKeyAndSnapshot(t *testing.T) {
	store := infrastructure.NewFavoritesStore()
	id := "11111111-1111-4111-8111-111111111111"
	for name, payload := range map[string]json.RawMessage{
		"bad key":     favoriteJSON(id, "nope", at, nil),
		"no snapshot": json.RawMessage(`{"id":"` + id + `","product_key":"off:5900000000000","updated_at":"2026-12-10T12:00:00Z"}`),
	} {
		t.Run(name, func(t *testing.T) {
			_, err := store.Decode(payload)
			wantRejection(t, err, sync.CodeValidation)
		})
	}
}

func TestRecentsAfterPushKeepsTheTwentyNewest(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewRecentsStore()
	user := newUser(t, pool)
	for i := range 25 {
		key := fmt.Sprintf("off:59000000000%02d", i)
		if err := putRecord(t, pool, store, user, recentJSON(key, at.Add(time.Duration(i)*time.Minute))); err != nil {
			t.Fatal(err)
		}
	}

	if err := store.AfterPush(ctx, sync.NewQuerier(pool), user); err != nil {
		t.Fatal(err)
	}

	got, err := store.Changes(ctx, sync.NewQuerier(pool), user, 0, 100, nil)
	if err != nil || len(got) != 20 {
		t.Fatalf("got %d %v; want 20", len(got), err)
	}
	oldest := at.Add(5 * time.Minute)
	for _, c := range got {
		if c.Record.UpdatedAt.Before(oldest) {
			t.Fatalf("an old recent survived: %v", c.Record.Key)
		}
	}
}

func TestRecentsAfterPushDoesNotTouchOtherUsers(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewRecentsStore()
	me, other := newUser(t, pool), newUser(t, pool)
	for i := range 3 {
		if err := putRecord(t, pool, store, other, recentJSON(fmt.Sprintf("off:5900000000%03d", i), at)); err != nil {
			t.Fatal(err)
		}
	}
	if err := store.AfterPush(ctx, sync.NewQuerier(pool), me); err != nil {
		t.Fatal(err)
	}

	got, _ := store.Changes(ctx, sync.NewQuerier(pool), other, 0, 10, nil)
	if len(got) != 3 {
		t.Fatalf("other user has %d recents; want 3", len(got))
	}
}

func TestRecentsPutReplacesTheRowOfTheSameKeyAndUsesLastUsedAtAsStamp(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewRecentsStore()
	user := newUser(t, pool)
	const key = "off:5900000000000"
	if err := putRecord(t, pool, store, user, recentJSON(key, at)); err != nil {
		t.Fatal(err)
	}
	if err := putRecord(t, pool, store, user, recentJSON(key, at.Add(time.Hour))); err != nil {
		t.Fatal(err)
	}

	got, err := store.Stored(ctx, sync.NewQuerier(pool), user, []string{key})

	if err != nil || len(got) != 1 || !got[key].UpdatedAt.Equal(at.Add(time.Hour)) || got[key].DeletedAt != nil {
		t.Fatalf("got %+v %v", got, err)
	}
}

func TestRecentsDecodeRefusesInvalidRecents(t *testing.T) {
	store := infrastructure.NewRecentsStore()
	for name, payload := range map[string]json.RawMessage{
		"bad key":  recentJSON("nope", at),
		"bad unit": json.RawMessage(`{"product_key":"off:5900000000000","product_snapshot":{},"last_quantity":1,"last_unit":"cup","last_used_at":"2026-12-10T12:00:00Z"}`),
		"zero qty": json.RawMessage(`{"product_key":"off:5900000000000","product_snapshot":{},"last_quantity":0,"last_unit":"g","last_used_at":"2026-12-10T12:00:00Z"}`),
	} {
		t.Run(name, func(t *testing.T) {
			_, err := store.Decode(payload)
			wantRejection(t, err, sync.CodeValidation)
		})
	}
}

func TestOwnProductsCountIncludesTombstonesAndSkipsOFFRowsAndOtherUsers(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewOwnProductsStore()
	me, other := newUser(t, pool), newUser(t, pool)
	mustInsertOFFRow(t, pool, "Cola", "5900000000001")
	deleted := at
	for _, step := range []struct {
		user    string
		payload json.RawMessage
	}{
		{me, ownJSON(newID(t, pool), "Mine", "", at, nil)},
		{me, ownJSON(newID(t, pool), "Gone", "", at, &deleted)},
		{other, ownJSON(newID(t, pool), "Theirs", "", at, nil)},
	} {
		if err := putRecord(t, pool, store, step.user, step.payload); err != nil {
			t.Fatal(err)
		}
	}

	got, err := store.Count(ctx, sync.NewQuerier(pool), me)

	if err != nil || got != 2 {
		t.Fatalf("Count = %d, %v; want 2", got, err)
	}
}

func TestFavoritesCountIncludesTombstonesAndNeverOtherUsersRows(t *testing.T) {
	ctx := context.Background()
	pool := freshDatabase(t, "")
	store := infrastructure.NewFavoritesStore()
	me, other := newUser(t, pool), newUser(t, pool)
	deleted := at
	for _, step := range []struct {
		user    string
		payload json.RawMessage
	}{
		{me, favoriteJSON(newID(t, pool), "off:5900000000001", at, nil)},
		{me, favoriteJSON(newID(t, pool), "off:5900000000002", at, &deleted)},
		{other, favoriteJSON(newID(t, pool), "off:5900000000003", at, nil)},
	} {
		if err := putRecord(t, pool, store, step.user, step.payload); err != nil {
			t.Fatal(err)
		}
	}

	got, err := store.Count(ctx, sync.NewQuerier(pool), me)

	if err != nil || got != 2 {
		t.Fatalf("Count = %d, %v; want 2", got, err)
	}
}
