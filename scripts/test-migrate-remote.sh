#!/bin/sh
# Test of scripts/migrate-remote.sh on the local Postgres (`make up` or `make db-migrate` first):
# empty database, repeat run, a new migration, a failing migration. Uses a scratch database and drops it.
# TEST_ADMIN_URL (required): a superuser URL of the local server, e.g. the compose database.
set -eu

: "${TEST_ADMIN_URL:?TEST_ADMIN_URL is required}"
db="migrate_remote_test"
base="${TEST_ADMIN_URL%/*}"
export DATABASE_URL="$base/$db"
tmp=$(mktemp -d)

cleanup() {
  rm -rf "$tmp"
  psql "$TEST_ADMIN_URL" -X -q -c "drop database if exists $db with (force)"
}
trap cleanup EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
count() { psql "$DATABASE_URL" -X -tA -c "select count(*) from public.schema_migrations"; }

psql "$TEST_ADMIN_URL" -X -q -c "drop database if exists $db with (force)" -c "create database $db"
psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 -f apps/api/db/local/00_auth_stub.sql

total=$(ls apps/api/db/migrations/*.sql | wc -l)

echo "== empty database"
sh scripts/migrate-remote.sh >"$tmp/run1.log"
[ "$(count)" = "$total" ] || fail "expected $total recorded migrations, got $(count)"
grep -q "done: $total applied" "$tmp/run1.log" || fail "first run did not apply all files"

echo "== repeat run"
sh scripts/migrate-remote.sh >"$tmp/run2.log"
[ "$(count)" = "$total" ] || fail "repeat run changed the record"
grep -q "done: 0 applied" "$tmp/run2.log" || fail "repeat run applied files again"

echo "== new migration"
cp apps/api/db/migrations/*.sql "$tmp/"
echo "create table public.migrate_probe (id int);" >"$tmp/9001_probe.sql"
MIGRATIONS_DIR="$tmp" sh scripts/migrate-remote.sh >"$tmp/run3.log"
grep -q "done: 1 applied" "$tmp/run3.log" || fail "new migration was not the only one applied"
[ "$(count)" = "$((total + 1))" ] || fail "new migration not recorded"

echo "== failing migration"
echo "create table public.migrate_half (id int); select 1/0;" >"$tmp/9002_fail.sql"
if MIGRATIONS_DIR="$tmp" sh scripts/migrate-remote.sh >"$tmp/run4.log" 2>&1; then fail "failing migration returned success"; fi
[ "$(count)" = "$((total + 1))" ] || fail "failed migration was recorded"
[ "$(psql "$DATABASE_URL" -X -tA -c "select to_regclass('public.migrate_half')")" = "" ] || fail "failed migration left a table behind"

echo "ok"
