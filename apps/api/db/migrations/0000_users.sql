-- Users known to the API (AD19). The auth provider owns sign-in; this table only anchors the user's rows, so the
-- schema runs on any Postgres. A row is created by the API on the first authenticated request; deleting the
-- account removes the user's data and sets deleted_at (a tombstone), so a still-valid token cannot bring the
-- account back (FR-016).
create table public.users (
  id         uuid primary key,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);
alter table public.users enable row level security;
-- Hosted Supabase exposes the public schema through its data API to the roles anon and authenticated.
-- Revoke only where those roles exist; on a plain Postgres this is a no-op.
do $$
declare r text;
begin
  for r in select rolname from pg_roles where rolname in ('anon', 'authenticated') loop
    execute format('revoke all on public.users from %I', r);
  end loop;
end $$;
