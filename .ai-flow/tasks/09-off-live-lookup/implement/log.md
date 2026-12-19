| Id | Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- | --- |
| E57 | 2026-12-18 17:05 | implement | Decision: workspace: feature branch | feature/09-off-live-lookup |
| E58 | 2026-12-18 17:05 | implement | Decision: stops: only when something comes up | |
| E59 | 2026-12-18 17:05 | implement | headroom: baseline taken | requests 97, compressed 94, removed 66352, avg 0.9%, cost without $5.60, with $5.14, compression savings $0.47, cache savings $38.66 |
| E60 | 2026-12-18 17:05 | implement | lock: locks/implement-4fbe0797-484d-4348-b8d6-b78fb6904258.json | |
| E61 | 2026-12-18 22:21 | implement | S1 started: Kontrakt openapi.yaml: ProductList.off_unavailable | |
| E62 | 2026-12-18 22:21 | implement | S1 done: Kontrakt openapi.yaml: ProductList.off_unavailable | files: apps/api/openapi.yaml, apps/mobile/openapi.yaml, internal/gen/openapi/openapi.gen.go, mobile lib/gen (product_list.dart, products_client.dart); snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E63 | 2026-12-18 22:21 | implement | S2 started: Migracja 0009_off_live_lookup.sql | |
| E64 | 2026-12-18 22:21 | implement | S2 done: Migracja 0009_off_live_lookup.sql | files: apps/api/db/migrations/0009_off_live_lookup.sql; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E65 | 2026-12-18 22:21 | implement | S3 started: Go domain off.go: OrderOFF, OFFProduct; usuniete MergeOFF, CountryTag, fix.go | |
| E66 | 2026-12-18 22:21 | implement | S3 done: Go domain off.go: OrderOFF, OFFProduct; usuniete MergeOFF, CountryTag, fix.go | files: domain/off.go, off_test.go, product.go, product_test.go, fix.go (deleted); Product.ManualFields removed; added OFFProduct helper and PolandTag; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E67 | 2026-12-18 22:22 | implement | S4 started: Go application ports.go: OFFCatalog, ErrOFFUnavailable; usuniete OFFSource, SyncStore, Locker | |
| E68 | 2026-12-18 22:22 | implement | S4 done: Go application ports.go: OFFCatalog, ErrOFFUnavailable; usuniete OFFSource, SyncStore, Locker | files: application/ports.go (Repository.Search/ByBarcode doc: own only; SQL change in S8); snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E69 | 2026-12-18 22:22 | implement | S5 started: Go application search.go: Search/LookupBarcode z OFF rownolegle; usuniete sync_off, gaps_fix | |
| E70 | 2026-12-18 22:22 | implement | S5 done: Go application search.go: Search/LookupBarcode z OFF rownolegle; usuniete sync_off, gaps_fix | files: application/search.go, fakes_test.go, products_test.go; deleted sync_off.go, sync_off_test.go, gaps_fix.go, gaps_fix_test.go; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E71 | 2026-12-18 22:24 | implement | S6 started: Go infrastructure off_client.go: klient OFF (Search-a-licious + product API) | |
| E72 | 2026-12-18 22:24 | implement | S6 done: Go infrastructure off_client.go: klient OFF (Search-a-licious + product API) | files: infrastructure/off_client.go, off_client_test.go; fixtures recorded from live OFF (hits[] with brands list, product{} wrapper with status); off_dump.go, off_dump_test.go, locker.go deleted; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E73 | 2026-12-18 22:24 | implement | S7 started: Go infrastructure off_guard.go: cache LRU+TTL i hamulec | |
| E74 | 2026-12-18 22:24 | implement | S7 done: Go infrastructure off_guard.go: cache LRU+TTL i hamulec | files: infrastructure/off_guard.go, off_guard_test.go; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E75 | 2026-12-18 22:26 | implement | S8 started: Go infrastructure repository.go bez OFF; testy repozytorium | |
| E76 | 2026-12-18 22:26 | implement | S8 done: Go infrastructure repository.go bez OFF; testy repozytorium | files: infrastructure/repository.go (own+shared only, manual_fields dropped from columns), repository_test.go, sync_stores_test.go (mustInsertOFFRow legacy helper), new migration_0009_test.go; deleted off_dump*, locker.go; migration_0007_test.go unchanged (no OFF rows); snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E77 | 2026-12-18 22:26 | implement | S9 started: Go transport handler.go: off_unavailable | |
| E78 | 2026-12-18 22:26 | implement | S9 done: Go transport handler.go: off_unavailable | files: transport/handler.go, handler_test.go; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E79 | 2026-12-18 22:26 | implement | S10 started: Go facade products.New + cmd/api + OFF_CONTACT; usuniety cmd/offsync | |
| E80 | 2026-12-18 22:26 | implement | S10 done: Go facade products.New + cmd/api + OFF_CONTACT; usuniety cmd/offsync | files: products/products.go, cmd/api/main.go, platform/config/config.go (+test, LoadDatabaseURL removed), sync/.../unit_of_work.go comment, .env.example, compose.yaml; deleted cmd/offsync, products/offsync.go; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E81 | 2026-12-18 22:26 | implement | S11 started: deploy-api.yml: --max-instances 1 i OFF_CONTACT | |
| E82 | 2026-12-18 22:26 | implement | S11 done: deploy-api.yml: --max-instances 1 i OFF_CONTACT | files: .github/workflows/deploy-api.yml; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E83 | 2026-12-18 22:31 | implement | S12 started: Mobile Drift off_products_table.dart + database v6 | |
| E84 | 2026-12-18 22:31 | implement | S12 done: Mobile Drift off_products_table.dart + database v6 | files: lib/products/infrastructure/off_products_table.dart (+.drift.dart), products.dart, app/database.dart, drift_schemas/drift_schema_v6.json; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E85 | 2026-12-18 22:31 | implement | S13 started: Mobile port OffProductCache + RemoteProducts | |
| E86 | 2026-12-18 22:31 | implement | S13 done: Mobile port OffProductCache + RemoteProducts | files: application/product_ports.dart, domain/product.dart (offCacheLimit); snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E87 | 2026-12-18 22:31 | implement | S15 started: Mobile api_products.dart: offUnavailable | |
| E88 | 2026-12-18 22:31 | implement | S15 done: Mobile api_products.dart: offUnavailable | files: infrastructure/api_products.dart; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E89 | 2026-12-18 22:31 | implement | S19 started: Mobile presentation: offProductCacheProvider, productsOffUnavailable | |
| E90 | 2026-12-18 22:31 | implement | S19 done: Mobile presentation: offProductCacheProvider, productsOffUnavailable | files: presentation/product_providers.dart, add_product_screen.dart, l10n/app_en.arb, app_pl.arb (gen-l10n output may need re-run via gen-dart); snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E91 | 2026-12-18 22:31 | implement | S20 started: Mobile app/: offProductCacheProvider override, clearLocalUserDataProvider | |
| E92 | 2026-12-18 22:31 | implement | S20 done: Mobile app/: offProductCacheProvider override, clearLocalUserDataProvider | files: app/local_user_data.dart (new), providers.dart, account_gone.dart, account_adapters.dart, router.dart; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E93 | 2026-12-18 22:31 | implement | S21 started: Komentarze i dokumentacja kodu | |
| E94 | 2026-12-18 22:31 | implement | S21 done: Komentarze i dokumentacja kodu | files: domain/product.dart, own_products_table.dart, product_ports.dart, products.go, repository.go docs; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E95 | 2026-12-18 22:31 | implement | S14 stopped: code done (drift_off_product_cache.dart), test left | test/products/infrastructure/drift_off_product_cache_test.dart not written |
| E96 | 2026-12-18 22:31 | implement | S16 stopped: code done (search_products.dart), tests left | search_products_test.dart still old (ctor now SearchProducts(local, api, cache, clock)); add cache and offUnavailable cases |
| E97 | 2026-12-18 22:31 | implement | S17 stopped: code done (lookup_barcode.dart), tests left | lookup_barcode_test.dart still old (ctor now LookupBarcode(local, api, cache, clock)); add API-first and cache fallback cases |
| E98 | 2026-12-18 22:31 | implement | S18 stopped: code done (record_recent.dart), test left | record_recent_test.dart: ctor now RecordRecent(store, clock, cache); add markLogged test |
| E99 | 2026-12-18 22:31 | implement | user stopped the run, continues next day | left: tests of S14, S16, S17, S18; fix api_products_test.dart (RemoteProducts) and app/database_migration_test.dart (add v5 to v6 case); rerun gen-dart if gen-l10n or drift files are stale; S22 docs (architecture, deploy, app-flow, prd, privacy-policy, local-android-testing); then /ai-flow:checks. Go code never compiled: run the Go checks first |
| E100 | 2026-12-18 22:31 | implement | lock released |  |
| E101 | 2026-12-18 22:31 | implement | finished | steps done 1-13, 15, 19-21; left 14, 16, 17, 18, 22 |
| E102 | 2026-12-19 09:00 | implement | resumed | steps left: 14, 16, 17, 18, 22; test fixes api_products_test, database_migration_test; stops kept: only when something comes up |
| E103 | 2026-12-19 09:00 | implement | lock: locks/implement-4fbe0797-484d-4348-b8d6-b78fb6904258.json | |
| E104 | 2026-12-19 09:00 | implement | Decision: stops: only when something comes up (kept from yesterday) | |
| E105 | 2026-12-19 10:37 | implement | test fixes: api_products_test.dart (RemoteProducts, offUnavailable), app/database_migration_test.dart (v5 to v6 case) | files: apps/mobile/test/products/infrastructure/api_products_test.dart, apps/mobile/test/app/database_migration_test.dart |
| E106 | 2026-12-19 10:37 | implement | S14 started: Mobile adapter test drift_off_product_cache_test.dart | |
| E107 | 2026-12-19 10:37 | implement | S14 done: Mobile adapter test drift_off_product_cache_test.dart | files: apps/mobile/test/products/infrastructure/drift_off_product_cache_test.dart (adapter lib/products/infrastructure/drift_off_product_cache.dart); snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E108 | 2026-12-19 10:37 | implement | S16 started: Mobile search_products.dart tests | |
| E109 | 2026-12-19 10:37 | implement | S16 done: Mobile search_products.dart tests | files: apps/mobile/test/products/application/search_products_test.dart, test/products/product_fakes.dart (FakeOffProductCache, offUnavailable); snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E110 | 2026-12-19 10:37 | implement | S17 started: Mobile lookup_barcode.dart tests | |
| E111 | 2026-12-19 10:37 | implement | S17 done: Mobile lookup_barcode.dart tests | files: apps/mobile/test/products/application/lookup_barcode_test.dart; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E112 | 2026-12-19 10:37 | implement | S18 started: Mobile record_recent.dart test: markLogged | |
| E113 | 2026-12-19 10:37 | implement | S18 done: Mobile record_recent.dart test: markLogged | files: apps/mobile/test/products/application/record_recent_test.dart; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E114 | 2026-12-19 10:37 | implement | test fixes: api_products_test (RemoteProducts, offUnavailable), app/database_migration_test (v5 to v6) | files: apps/mobile/test/products/infrastructure/api_products_test.dart, apps/mobile/test/app/database_migration_test.dart |
| E115 | 2026-12-19 10:41 | implement | S22 started: docs that the change made stale: architecture, deploy, app-flow, prd, privacy-policy (PL, EN), local-android-testing |  |
| E116 | 2026-12-19 10:41 | implement | S22 done: docs that the change made stale: architecture, deploy, app-flow, prd, privacy-policy (PL, EN), local-android-testing | files: .ai-flow/docs/architecture.md (AD13, AD18, layout, hosting), deploy.md (OFF section replaced, OFF_CONTACT, max-instances, VACUUM FULL), app-flow.md, prd.md (FR-005/006/007, sources, products model, M4, D-76 superseded, D-79 new), privacy-policy.md (PL, EN), local-android-testing.md; snapshot: 8917dec308afe112ec6e5b13c9be6caf7426a4a8 |
| E117 | 2026-12-19 10:41 | implement | deviation: Go and Dart checks not run in this run (blocked by the lock); formatting not run | user runs /ai-flow:checks; dart format and gofmt may need a pass |
| E118 | 2026-12-19 10:41 | implement | finished | steps done 1-22; left none; checks: not run in implement, use /ai-flow:checks |
| E119 | 2026-12-19 10:41 | implement | lock released |  |
