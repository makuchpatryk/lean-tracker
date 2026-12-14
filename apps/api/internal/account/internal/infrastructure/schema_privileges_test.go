package infrastructure_test

import (
	"context"
	"testing"
)

// userTables are the tables that hold a user's rows, public.users included.
var userTables = []string{
	"public.users", "public.user_settings", "public.products",
	"public.diary_entries", "public.favorites", "public.recents", "public.meals",
}

// Hosted Supabase serves the public schema through its data API to the roles anon and authenticated
// and grants them every new table by default. The migrations must take that away, so a user's rows
// are reachable only through the API (AD19). The roles exist on the local supabase/postgres image;
// on a plain Postgres there is nothing to check.
func TestMigrationsLeaveSupabaseDataAPIRolesNoAccessToUserTables(t *testing.T) {
	// The prelude is what a hosted Supabase project sets up before any migration runs.
	pool := migratedDatabase(t, `do $$ begin
	  if (select count(*) from pg_roles where rolname in ('anon', 'authenticated')) = 2 then
	    alter default privileges in schema public grant all on tables to anon, authenticated;
	  end if;
	end $$`)
	var roles int
	if err := pool.QueryRow(context.Background(),
		`select count(*) from pg_roles where rolname in ('anon', 'authenticated')`).Scan(&roles); err != nil {
		t.Fatal(err)
	}
	if roles != 2 {
		t.Skip("roles anon and authenticated do not exist on this server")
	}

	for _, role := range []string{"anon", "authenticated"} {
		for _, table := range userTables {
			var granted bool
			err := pool.QueryRow(context.Background(),
				`select has_table_privilege($1, $2, 'select, insert, update, delete')`, role, table).Scan(&granted)
			if err != nil {
				t.Fatalf("%s on %s: %v", role, table, err)
			}
			if granted {
				t.Errorf("role %s has privileges on %s, want none", role, table)
			}
		}
	}
}
