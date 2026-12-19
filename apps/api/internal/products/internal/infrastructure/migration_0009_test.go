package infrastructure_test

import (
	"context"
	"os"
	"path/filepath"
	"testing"
)

func TestMigration0009DeletesOFFRowsAndKeepsOwnProducts(t *testing.T) {
	// AD13: Open Food Facts is asked live; 0009 removes the stored OFF rows and the unique index that only
	// they used, and leaves the own products and the columns the previous API still reads.
	ctx := context.Background()
	pool := freshDatabase(t, "0009")
	me := newUser(t, pool)
	mine := newID(t, pool)
	if _, err := pool.Exec(ctx, `insert into products (id, source, owner_id, name, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, updated_at)
values ($1::uuid, 'own', $2::uuid, 'Mine', 'g', 10, 1, 1, 1, now())`, mine, me); err != nil {
		t.Fatal(err)
	}
	if _, err := pool.Exec(ctx, `insert into products (id, source, barcode, name, base_unit, kcal_per_100, protein_per_100, fat_per_100, carbs_per_100, updated_at)
select gen_random_uuid(), 'off', '1000000' || g, 'Off ' || g, 'g', 10, 1, 1, 1, now() from generate_series(1, 5) g`); err != nil {
		t.Fatal(err)
	}
	migration, err := os.ReadFile(filepath.Join(dbDir, "migrations", "0009_off_live_lookup.sql"))
	if err != nil {
		t.Fatal(err)
	}

	if _, err := pool.Exec(ctx, string(migration)); err != nil {
		t.Fatalf("apply 0009: %v", err)
	}

	var off, own int
	if err := pool.QueryRow(ctx, `select count(*) filter (where source = 'off'), count(*) filter (where source = 'own') from products`).Scan(&off, &own); err != nil {
		t.Fatal(err)
	}
	if off != 0 || own != 1 {
		t.Errorf("rows after 0009: %d OFF, %d own; want 0 and 1", off, own)
	}
	var indexes int
	if err := pool.QueryRow(ctx, `select count(*) from pg_indexes where tablename = 'products' and indexname = 'products_off_barcode_live_key'`).Scan(&indexes); err != nil || indexes != 0 {
		t.Errorf("OFF barcode index count = %d, %v, want 0", indexes, err)
	}
}
