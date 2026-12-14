-- Custom meals (BR-005, FR-013): a user's own list of meals. A row is identified by (user_id, id); the id of
-- a default meal is its fixed key (breakfast, second_breakfast, lunch, snack, dinner), a custom meal gets a
-- uuid. name null means the app shows the translated name of a default meal. A deleted meal stays as a
-- tombstone (deleted_at) so the deletion syncs. diary_entries.meal holds a meal id with no foreign key: an
-- entry written on a phone that has not yet seen a deletion must still be accepted.
create table public.meals (
  user_id    uuid not null references public.users(id) on delete cascade,
  id         text not null check (char_length(id) between 1 and 64),
  name       text check (name is null or char_length(btrim(name)) between 1 and 40),
  position   integer not null check (position between 0 and 999),
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_seq bigint not null default nextval('public.sync_seq'),
  primary key (user_id, id)
);
create index meals_user_seq_idx on public.meals (user_id, server_seq);
alter table public.meals enable row level security;
-- Revoke the Supabase data API roles only where they exist (see 0000_users.sql).
do $$
declare r text;
begin
  for r in select rolname from pg_roles where rolname in ('anon', 'authenticated') loop
    execute format('revoke all on public.meals from %I', r);
  end loop;
end $$;

-- The four fixed meals are no longer the only ones: an entry may name any meal id.
alter table public.diary_entries drop constraint diary_entries_meal_check;
alter table public.diary_entries
  add constraint diary_entries_meal_check check (char_length(meal) between 1 and 64);
