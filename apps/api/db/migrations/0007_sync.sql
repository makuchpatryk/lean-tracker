-- Sync (M6, FR-013): every syncable table carries server_seq, the pull cursor. The sequence is global;
-- each store bumps server_seq explicitly on every write (nextval), never a trigger. Existing rows get
-- distinct values from the column default when it is added.
create sequence public.sync_seq;

alter table public.user_settings add column server_seq bigint not null default nextval('public.sync_seq');
alter table public.products      add column server_seq bigint not null default nextval('public.sync_seq');
alter table public.diary_entries add column server_seq bigint not null default nextval('public.sync_seq');
alter table public.favorites     add column server_seq bigint not null default nextval('public.sync_seq');
alter table public.recents       add column server_seq bigint not null default nextval('public.sync_seq');

create index user_settings_user_seq_idx on public.user_settings (user_id, server_seq);
create index diary_entries_user_seq_idx on public.diary_entries (user_id, server_seq);
create index favorites_user_seq_idx     on public.favorites (user_id, server_seq);
create index recents_user_seq_idx       on public.recents (user_id, server_seq);
create index products_owner_seq_idx     on public.products (owner_id, server_seq) where source = 'own';

-- A favorite is identified by (user_id, product_key) in sync (D-77): one row per key, deleted or not.
-- Collapse older duplicates first (keep the live row, else the latest), then swap the partial unique
-- index for a full one.
delete from public.favorites f
 using (
   select id, row_number() over (
            partition by user_id, product_key
            order by (deleted_at is null) desc, updated_at desc, id
          ) as rn
     from public.favorites
 ) d
 where f.id = d.id and d.rn > 1;

drop index public.favorites_user_key_live_key;
create unique index favorites_user_key_key on public.favorites (user_id, product_key);
