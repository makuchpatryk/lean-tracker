create table public.user_settings (
  user_id        uuid primary key references public.users(id) on delete cascade,
  goal_kcal      integer not null check (goal_kcal between 500 and 10000),
  goal_protein_g integer not null check (goal_protein_g between 0 and 1000),
  goal_fat_g     integer not null check (goal_fat_g between 0 and 1000),
  goal_carbs_g   integer not null check (goal_carbs_g between 0 and 1000),
  updated_at     timestamptz not null
);
alter table public.user_settings enable row level security;
-- Revoke the Supabase data API roles only where they exist (see 0000_users.sql).
do $$
declare r text;
begin
  for r in select rolname from pg_roles where rolname in ('anon', 'authenticated') loop
    execute format('revoke all on public.user_settings from %I', r);
  end loop;
end $$;
