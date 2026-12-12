#!/bin/sh
# Apply the SQL migrations of apps/api/db/migrations to a hosted Postgres (Supabase), in file order.
# Applied files are recorded in public.schema_migrations(name, applied_at) and skipped on the next run, so the
# runner is safe to repeat. Each file runs in one transaction together with its record: a failure leaves no
# half-applied file. Migrations are forward-only: there is no rollback, and an applied file must never be edited
# (the runner stores the name, not a checksum).
#
# DATABASE_URL (required): for GitHub runners use the Supabase pooler URL in session mode (the direct host is IPv6 only).
# MIGRATIONS_DIR (optional): defaults to apps/api/db/migrations; the tests point it at a scratch directory.
set -eu

: "${DATABASE_URL:?DATABASE_URL is required}"
dir="${MIGRATIONS_DIR:-apps/api/db/migrations}"
psql_run() { psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 "$@"; }

psql_run -c "create table if not exists public.schema_migrations (
  name       text primary key,
  applied_at timestamptz not null default now()
);
alter table public.schema_migrations enable row level security;
do \$\$
declare r text;
begin
  for r in select rolname from pg_roles where rolname in ('anon', 'authenticated') loop
    execute format('revoke all on public.schema_migrations from %I', r);
  end loop;
end \$\$;"

applied=0
for file in "$dir"/*.sql; do
  [ -e "$file" ] || { echo "no migrations in $dir" >&2; exit 1; }
  name=$(basename "$file")
  # The name goes into SQL below; only the NNNN_snake_case.sql form is accepted.
  case "$name" in
    [0-9][0-9][0-9][0-9]_*.sql) ;;
    *) echo "bad migration name: $name" >&2; exit 1 ;;
  esac
  case "$name" in
    *[!a-z0-9_.]*) echo "bad migration name: $name" >&2; exit 1 ;;
  esac
  if [ "$(psql_run -tA -c "select 1 from public.schema_migrations where name = '$name'")" = "1" ]; then
    echo "skip  $name"
    continue
  fi
  echo "apply $name"
  psql_run --single-transaction -f "$file" -c "insert into public.schema_migrations (name) values ('$name')"
  applied=$((applied + 1))
done
echo "done: $applied applied"
