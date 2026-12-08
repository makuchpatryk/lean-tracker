# Fix: M4 - produkty, skan, wyszukiwanie
Source: review R1 R2 R3 R4 R5 R6

## Goal
Make the Go and Dart gates green again (test stubs and tests that do not compile, validation message mismatch). Also fix three minor issues: the module boundary in `app/database.dart`, own-product saves that wait for the network, and a search request on every keystroke.

## Approach
- **[decision]** Go `testAPI` stubs embed a nil `openapi.StrictServerInterface` and override only the methods under test. The same pattern goes into `router_test.go`, `settings/.../handler_test.go` and `products/.../handler_test.go`, which drops its "not under test" settings stubs. New routes no longer break these tests, and a stray call panics and fails the test. Rejected: hand-written stub methods per route. (Q27)
- **[decision]** Products validation messages get their closing period in one transport helper, `invalidBody(*domain.ValidationError)` = `validationBody(err.Error() + ".")`, used at all 4 sites. `domain.ValidationError.Error()` and the `offsync` output do not change. Rejected: period in domain `Error()`. (Q28)
- **[decision]** `lib/products/products.dart` exports `ownProductsUserBarcodeIdx` and `favoritesUserKeyIdx` with `show` from the generated files. `app/database.dart` drops its direct `*.drift.dart` imports. Rejected: a module migration function, or exporting the generated files whole. (Q29)
- **[decision]** Dart tests import the generated `infrastructure/*_table.drift.dart` files directly for companions, and import `package:drift/drift.dart` with `hide isNull, isNotNull`. Rejected: raw SQL inserts. (Q30)
- **[decision]** `CreateOwn`, `EditOwn` and `DeleteOwn` start the API call without awaiting it (`unawaited(...)` with `.ignore()`, so non-Dio errors are swallowed too). They return right after the local write. Rejected: await with a timeout, moving the push to `app/`. (Q31)
- **[decision]** `AddProductScreen` debounces name search with a private 300 ms `Timer`. `onSubmitted` cancels the timer and searches at once, the `_searchId` stale-answer guard stays, and the timer is cancelled in `dispose`. Rejected: 500 ms, debounce in `SearchProducts`. (Q32)
- **[fit]** R4 follows architecture.md "Dependency rules" and AD12 (a module is reached through its public file). R5 follows "Local first" (AD4). The tests use fake time and no sleeps (code-quality "Tests"). (Q29, Q31, Q32)

## Steps
1. [x] `apps/api/internal/platform/httpapi/router_test.go`: `testAPI` embeds `openapi.StrictServerInterface` (nil) next to `health`. Keep `GetHealth`, `GetSettings` and `PutSettings`. `health_test.go` compiles unchanged. (R1)
2. [x] `apps/api/internal/settings/internal/transport/handler_test.go`: `testAPI` embeds `*transport.Handler` and `openapi.StrictServerInterface` (nil), and keeps only the `GetHealth` stub if the router setup needs it (otherwise drop it). (R1)
3. [x] `apps/api/internal/products/internal/transport/handler_test.go`: same pattern. Embed the interface and remove the `GetHealth`, `GetSettings` and `PutSettings` "not under test" stubs. (R1)
4. [x] `apps/api/internal/products/internal/transport/handler.go`: add `invalidBody(err *domain.ValidationError) openapi.Error` that returns `validationBody(err.Error() + ".")`. Use it in `SearchProducts`, `GetProductsByBarcode`, `CreateProduct` and `UpdateProduct` in place of `validationBody(invalid.Error())`. Check that `handler_test.go` expects the period for every route it tests (search and barcode messages too). (R2)
5. [x] Run `make test-go` and `make lint-go`. Fix every lint finding the now-working linters report in the touched Go packages. If a Go test fails because product code behaves wrong, stop and go back to the user (Q34). (R1, R2)
6. [x] `apps/mobile/lib/products/products.dart`: add `export 'infrastructure/own_products_table.drift.dart' show ownProductsUserBarcodeIdx;` and `export 'infrastructure/favorites_table.drift.dart' show favoritesUserKeyIdx;`. In `apps/mobile/lib/app/database.dart`, remove the two `../products/infrastructure/*.drift.dart` imports and keep the imports sorted. (R4)
7. [x] `apps/mobile/test/products/infrastructure/database_migration_test.dart` and `drift_local_products_test.dart`: import the needed `package:lean_tracker/products/infrastructure/{own_products_table,favorites_table,recents_table}.drift.dart`, and import `package:drift/drift.dart` with `hide isNull, isNotNull`. In `apps/mobile/test/products/presentation/scan_screen_test.dart`, remove the unused `package:flutter/material.dart` import. (R3)
8. [x] `apps/mobile/lib/products/application/own_products.dart`: `_stored` and `DeleteOwn` start `api.push` / `api.delete` with `unawaited(... .ignore())` (import `dart:async`) and return without waiting. Update the doc comments (the API is told in the background, and a failure is not a user error). (R5)
9. [x] `apps/mobile/test/products/product_fakes.dart` + `test/products/application/own_products_test.dart`: the fake `ProductsApi` can hold `push` / `delete` on a `Completer`. New tests: `CreateOwn`, `EditOwn` and `DeleteOwn` return `OwnProductSaved` / `deleted` while the API call is still pending, and the call was made. Existing assertions stay. (R5)
10. [x] `apps/mobile/lib/products/presentation/add_product_screen.dart`: add a private `_debounce = Duration(milliseconds: 300)` and a `Timer? _pending`. `onChanged` restarts the timer, which calls `_search` when it fires. `onSubmitted` cancels the timer and calls `_search` at once. Cancel the timer in `dispose`. (R6)
11. [x] `apps/mobile/test/products/presentation/add_product_screen_test.dart` (tag `widget`): type three characters with `pump(100 ms)` between them, and expect the fake search to be called once, with the full text, only after `pump(300 ms)`. Submitting searches without waiting. Fake time only, no real sleep. Adjust existing tests that expected an immediate search. (R6)
12. [x] Run `make lint-dart` and `make test-dart`. Both must be clean, and the migration and `DriftLocalProducts` tests must actually run. If one fails because product code behaves wrong (not the test), stop and go back to the user (Q34). (R3, R4, R5, R6)

## Edge cases and risks
- Typing continues while an older search is still running -> the debounce plus the `_searchId` guard drop the stale answer. (Q32)
- The screen closes while the debounce timer is pending -> the timer is cancelled in `dispose`, so there is no `setState` after unmount. (Q32)
- The API adapter throws a non-Dio error in the background -> `.ignore()` swallows it, and the device copy stays the truth. (Q31)
- **[risk]** Fire-and-forget requests for one product can arrive out of order (create then quick edit, or edit then delete), so the server copy can be stale while the device is right. Accepted, because M6 sync reconciles the server copies. (Q33)
- **[risk]** Linters stopped by `typecheck` and the never-run Dart tests may show new failures. Lint findings are fixed in place. A failure caused by product behaviour stops implementation for a decision. (Q34)

## Tests
- Go stubs compile, and the existing router, health and settings tests run again in `apps/api/internal/platform/httpapi/` and `apps/api/internal/settings/internal/transport/` - covers steps 1-3 (Q27)
- Validation messages end with a period in `apps/api/internal/products/internal/transport/handler_test.go` - covers step 4 (Q28)
- Drift migration v1 -> v2 and `DriftLocalProducts` run in `apps/mobile/test/products/infrastructure/` - covers steps 6-7 (Q29, Q30)
- Use cases return without waiting for a pending API call in `apps/mobile/test/products/application/own_products_test.dart` - covers steps 8-9 (Q31)
- Debounced search in `apps/mobile/test/products/presentation/add_product_screen_test.dart` - covers steps 10-11 (Q32)
- For the `test` stage: `repository_test.go` with `TEST_DATABASE_URL`, and a check on a device that an own product saves at once on a slow or offline network.

## Done when
- `make test-go`, `make lint-go`, `make test-dart`, `make lint-dart` and `make check-contract` are green.
- `app/database.dart` imports nothing from `lib/products/` except `products.dart`.
- Own-product create, edit and delete return without waiting for the network, and name search sends one request per typing pause.
