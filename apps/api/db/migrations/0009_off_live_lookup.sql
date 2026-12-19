-- Open Food Facts is asked live by the API and cached on the phone (AD13): the server keeps no OFF rows.
-- The columns source and manual_fields and their constraints stay, so the previous API version keeps working
-- on this schema (it just finds no OFF products). DELETE does not shrink the table file: the owner runs
-- VACUUM FULL public.products after the deploy (see deploy.md).
delete from public.products where source = 'off';
drop index if exists public.products_off_barcode_live_key;
