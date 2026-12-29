package infrastructure_test

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"testing"

	"github.com/jackc/pgx/v5/pgconn"
)

func TestMigration0007CollapsesDuplicateFavoritesAndStampsExistingRows(t *testing.T) {
	// 0007 on data written before it: a key with a live row and a newer deleted twin keeps the live row,
	// a key deleted twice keeps the newer one, the full unique index then forbids a second row per key,
	// and every existing row gets its own server_seq from the global sequence.
	ctx := context.Background()
	pool := freshDatabase(t, "0007_sync.sql")
	me := newUser(t, pool)
	live, newerDeleted, olderDeleted, newestDeleted := newID(t, pool), newID(t, pool), newID(t, pool), newID(t, pool)
	for _, row := range []struct {
		id, key, updated string
		deleted          bool
	}{
		{live, "off:111", "2026-12-01T10:00:00Z", false},
		{newerDeleted, "off:111", "2026-12-05T10:00:00Z", true},
		{olderDeleted, "off:222", "2026-12-02T10:00:00Z", true},
		{newestDeleted, "off:222", "2026-12-06T10:00:00Z", true},
	} {
		if _, err := pool.Exec(ctx, `insert into favorites (id, user_id, product_key, product_snapshot, updated_at, deleted_at)
values ($1::uuid, $2::uuid, $3, '{}', $4::timestamptz, case when $5 then $4::timestamptz end)`, row.id, me, row.key, row.updated, row.deleted); err != nil {
			t.Fatal(err)
		}
	}
	if _, err := pool.Exec(ctx, `insert into diary_entries (id, user_id, entry_date, meal, product_name, source, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, quantity, unit, updated_at)
values ($1::uuid, $2::uuid, '2026-12-01', 'lunch', 'Oats', 'manual', 'g', 370, 13, 7, 60, 80, 'g', now())`, newID(t, pool), me); err != nil {
		t.Fatal(err)
	}
	if _, err := pool.Exec(ctx, `insert into recents (user_id, product_key, product_snapshot, last_quantity, last_unit, last_used_at, updated_at)
values ($1::uuid, 'off:333', '{}', 100, 'g', now(), now())`, me); err != nil {
		t.Fatal(err)
	}
	migration, err := os.ReadFile(filepath.Join(dbDir, "migrations", "0007_sync.sql"))
	if err != nil {
		t.Fatal(err)
	}

	if _, err := pool.Exec(ctx, string(migration)); err != nil {
		t.Fatalf("apply 0007: %v", err)
	}

	kept := map[string]string{}
	rows, err := pool.Query(ctx, `select product_key, id::text from favorites where user_id = $1::uuid`, me)
	if err != nil {
		t.Fatal(err)
	}
	defer rows.Close()
	for rows.Next() {
		var key, id string
		if err := rows.Scan(&key, &id); err != nil {
			t.Fatal(err)
		}
		kept[key] = id
	}
	if err := rows.Err(); err != nil {
		t.Fatal(err)
	}
	if len(kept) != 2 || kept["off:111"] != live || kept["off:222"] != newestDeleted {
		t.Errorf("kept favorites = %v; want off:111 -> the live row %s and off:222 -> the newer row %s", kept, live, newestDeleted)
	}

	_, err = pool.Exec(ctx, `insert into favorites (id, user_id, product_key, product_snapshot, updated_at) values ($1::uuid, $2::uuid, 'off:111', '{}', now())`, newID(t, pool), me)
	var pgErr *pgconn.PgError
	if !errors.As(err, &pgErr) || pgErr.ConstraintName != "favorites_user_key_key" {
		t.Errorf("second row for off:111: error %v; want a violation of favorites_user_key_key", err)
	}

	var total, distinct int
	if err := pool.QueryRow(ctx, `select count(*), count(distinct server_seq) from (
  select server_seq from favorites union all select server_seq from diary_entries union all select server_seq from recents) s`).Scan(&total, &distinct); err != nil {
		t.Fatal(err)
	}
	if total != 4 || distinct != 4 {
		t.Errorf("server_seq: %d rows, %d distinct values; want 4 rows (2 favorites, 1 entry, 1 recent) with 4 distinct", total, distinct)
	}
}
