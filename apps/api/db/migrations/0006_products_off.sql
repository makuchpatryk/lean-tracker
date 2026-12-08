-- Open Food Facts rows live in the same table as own products (AD13): owner_id is null, source = 'off'.
-- Rows from 0002 are own products and take the default source 'own'.
create extension if not exists pg_trgm;

alter table public.products alter column owner_id drop not null;
-- An OFF product without name or kcal is stored incomplete and hidden (deleted_at set) until the author
-- fixes the fields with offsync --fix; an own product is always complete.
alter table public.products alter column name drop not null;
alter table public.products alter column kcal_per_100 drop not null;
alter table public.products add column source text not null default 'own' check (source in ('off', 'own'));
-- Names of the fields an author fixed by hand; the OFF sync never overwrites them.
alter table public.products add column manual_fields jsonb not null default '[]'
  check (jsonb_typeof(manual_fields) = 'array');
alter table public.products add constraint products_complete_check
  check ((name is not null and kcal_per_100 is not null) or (source = 'off' and deleted_at is not null));
alter table public.products add constraint products_source_owner_check
  check ((source = 'own') = (owner_id is not null));

-- One live OFF row per barcode. Own rows keep their per-owner unique index from 0002.
create unique index products_off_barcode_live_key
  on public.products (barcode) where source = 'off' and deleted_at is null;
-- Barcode lookup of own and shared products by any caller (the OFF rows use the unique index above).
create index products_own_barcode_idx
  on public.products (barcode) where source = 'own' and barcode is not null and deleted_at is null;
-- Name search: ILIKE '%q%' uses the trigram index, no lower() needed.
create index products_name_trgm_idx
  on public.products using gin (name gin_trgm_ops) where deleted_at is null;
