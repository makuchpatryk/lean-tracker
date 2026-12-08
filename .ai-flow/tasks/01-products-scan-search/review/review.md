# Review: M4 - produkty, skan, wyszukiwanie

## Round 1

Reviewed 2026-12-08 19:45 — scope: uncommitted changes of task 01-products-scan-search — workspace: feature/01-products-scan-search — checks: Tests, Lint, Types

Checks: `make check-contract` pass. `make test-go` fail (R1, R2). `make lint-go` fail (R1; typecheck stops the other linters, so a rerun after the fix may show more). `make lint-dart` fail (R3). `make test-dart` fail: 280 pass, 2 files do not load (R3). Extra: `repository_test.go` run by hand with `TEST_DATABASE_URL` on the local Postgres (throwaway database): 18 tests pass.

### Important
- [x] R1 Go test stubs do not implement the extended server interface — apps/api/internal/platform/httpapi/router_test.go:21, apps/api/internal/settings/internal/transport/handler_test.go:50 -> fix-review-1.md
  - Source: plan "Done when" (`make lint`, `make test` green); step 1 and step 8 (contract gained product routes); check `make test-go`, `make lint-go`
  - Issue: `testAPI` in both test files has no product methods, so `openapi.StrictServerInterface` is not satisfied. Packages `platform/httpapi` and `settings/internal/transport` do not build their tests.
  - Evidence: `internal/platform/httpapi/router_test.go:51:38: cannot use newTestAPI(fakePinger{}) ... testAPI does not implement openapi.StrictServerInterface (missing method CreateProduct)`; same at `health_test.go:23:54` and `settings/internal/transport/handler_test.go:61:54` (golangci-lint: `typecheck`)
  - Expected: both test files compile against the current generated interface, `make test-go` builds every package, and `make lint-go` reaches its real linters. Any new lint finding that appears then is fixed too.
  - Why: the settings and health tests (existing behaviour) no longer run; the Go gate is red.
- [x] R2 Create-product validation message and its test disagree — apps/api/internal/products/internal/transport/handler.go:200, handler_test.go:323 -> fix-review-1.md
  - Source: plan step 8 (`transport/handler_test.go`); check `make test-go`; pattern of `settings/internal/transport/handler.go:62` (message is a sentence with a closing period)
  - Issue: `TestCreateInvalidAndMalformedBodiesAre400` expects `kcal_per_100 must be from 0 to 9999.` but the handler sends the domain text without the period (`ValidationError.Error()` passed straight to `validationBody`).
  - Evidence: `handler_test.go:323: error = {Code:VALIDATION_ERROR Message:kcal_per_100 must be from 0 to 9999}`
  - Expected: validation messages of the products routes (search, barcode, create, update) follow the same sentence form as the settings route, and the test and the handler agree. `go test ./internal/products/...` passes.
  - Why: red test; API messages inconsistent between modules.
- [x] R3 Two new Dart test files do not compile; `make lint-dart` fails — apps/mobile/test/products/infrastructure/database_migration_test.dart:54, drift_local_products_test.dart:27, apps/mobile/test/products/presentation/scan_screen_test.dart:4 -> fix-review-1.md
  - Source: plan step 10 (test of migration v1 -> v2), step 12 (repository test); "Done when" `make lint`, `make test`; code-quality "Tests" (tests written with the code, lint clean)
  - Issue: the tests use `OwnProductsCompanion`, `FavoriteProductsCompanion`, `RecentProductsCompanion` without importing the generated `*.drift.dart`; `isNull` is ambiguous between `drift` and `flutter_test`; `scan_screen_test.dart` has an unused import.
  - Evidence: `database_migration_test.dart:54:13 • Undefined name 'OwnProductsCompanion'`, `drift_local_products_test.dart:27:9 • Undefined name 'FavoriteProductsCompanion'`, `The name 'isNull' is defined in the libraries ...`, `scan_screen_test.dart:4:8 • Unused import: 'package:flutter/material.dart'` (10 analyzer issues; `flutter test`: `Failed to load` for both files)
  - Expected: both files compile and run green; the v1 -> v2 migration test and the `DriftLocalProducts` tests actually execute; `make lint-dart` reports no issue.
  - Why: the schema migration of installed M3 apps and the local products repository are untested while the gate looks done.

### Minor
- [x] R4 `app/database.dart` imports products internals past the public file — apps/mobile/lib/app/database.dart:7 -> fix-review-1.md
  - Source: architecture.md "Dependency rules" (a module is reached only through its public file) and AD12 (tables exported through the public file)
  - Issue: `app/database.dart` imports `../products/infrastructure/favorites_table.drift.dart` and `own_products_table.drift.dart` to reach the index objects used in `onUpgrade`. The diary and settings tables are reached only through their public file. The two imports are also out of order next to `../products/products.dart`.
  - Evidence: `import '../products/infrastructure/favorites_table.drift.dart';`
  - Expected: `app/` reaches the products tables and the objects it needs for the v2 upgrade only through `lib/products/products.dart`, in the same way as the diary and settings modules; import order is clean.
  - Why: breaks the module boundary the docs set; the next table change in `products` can break `app/`.
- [x] R5 Saving an own product waits for the network — apps/mobile/lib/products/application/own_products.dart:83 -> fix-review-1.md
  - Source: architecture.md "Local first" (the device writes first; feature modules do not know if they are online, AD4); BR-014
  - Issue: `CreateOwn`, `EditOwn` (via `_stored`) await `api.push` before returning. `push` is a PUT, and on 404 a second request (POST), each with a 10 s timeout. The form stays busy until the network answers, although the device write already succeeded. `DeleteOwn` awaits `api.delete` the same way.
  - Evidence: `await api.push(product); return OwnProductSaved(product);`
  - Expected: after the device write succeeds the save result is returned without waiting for the API call; the API call still happens and a failure is still not an error for the user.
  - Why: on a slow or stalling connection the user waits up to 20 s to save a product that is already stored.
- [x] R6 Name search sends a request on every keystroke — apps/mobile/lib/products/presentation/add_product_screen.dart:78 -> fix-review-1.md
  - Source: plan Approach (statement_timeout for 2-character queries, Q26); NFR cost note: 2-character `ILIKE '%ab%'` scans the whole OFF table
  - Issue: `onChanged: _search` starts `SearchProducts` for each character. The `_searchId` guard drops stale answers, but the server still runs every query, each one up to the 3 s timeout, one connection each.
  - Evidence: `onChanged: _search,`
  - Expected: a pause in typing (short debounce) starts the search, so fast typing does not send a request per character; the stale-answer guard stays. A widget test covers it without sleeping real time.
  - Why: load on the API and database that the plan already marked as the costly case.

Verdict: changes requested (6 items)
