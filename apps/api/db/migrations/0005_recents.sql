create table public.recents (
  user_id          uuid not null references public.users(id) on delete cascade,
  product_key      text not null check (product_key ~ '^(off|own):.+'),
  product_snapshot jsonb not null check (jsonb_typeof(product_snapshot) = 'object'),
  last_quantity    numeric(7,1) not null check (last_quantity between 0.1 and 10000),
  last_unit        text not null,
  last_used_at     timestamptz not null,
  updated_at       timestamptz not null,
  primary key (user_id, product_key)
);
alter table public.recents enable row level security;
-- Revoke the Supabase data API roles only where they exist (see 0000_users.sql).
do $$
declare r text;
begin
  for r in select rolname from pg_roles where rolname in ('anon', 'authenticated') loop
    execute format('revoke all on public.recents from %I', r);
  end loop;
end $$;
