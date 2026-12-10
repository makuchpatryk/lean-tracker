# Tests: M6 - synchronizacja

## Round 1

Tested 2026-12-10 23:14 — scope: task 03-synchronization (uncommitted changes, 170 plików) — workspace: feature/03-synchronization — checks: make test (pass)

### Test setup
- Languages and frameworks: Go 1.27 (API, pgx, oapi-codegen strict server), Dart/Flutter 3.44 (Riverpod, Drift, Dio, swagger_parser)
- Test frameworks and helpers: `go test`; `flutter_test` + Drift in-memory DB, fakes w `test/sync/application/fakes.dart`, `EngineHarness`, helper migracji Drift (`test/app/generated_migrations`); Go: `freshDatabase`/`openDB` z `TEST_DATABASE_URL`
- Tests live in: Go `*_test.go` obok kodu (`apps/api/internal/**`); Dart `apps/mobile/test/<moduł>/` (lustro `lib/`), tag `widget` dla testów widżetów
- Run with: `make test` (`test-go` + `test-dart`), `make test-fast`; testy z bazą tylko z `TEST_DATABASE_URL`
- Types today: unit ~790 (Go 207 funkcji, Dart 583 przypadki), integration: Go z Postgresem (DB-gated, w CI pomijane) + Drift in-memory, e2e 0 (`integration_test/` nie istnieje)

Close first: TST1 Testy Go z bazą są pomijane w CI

### High
- [x] TST1 Testy Go z bazą są pomijane w CI — .github/workflows/ci.yml:35 -> fix-test-1.md
  - Area: 4 Data and persistence
  - Kind: weak
  - Type: integration (SQL, `pg_advisory_xact_lock`, SAVEPOINT i migracja `0007` da się sprawdzić tylko na prawdziwym Postgresie; fake ich nie złapie)
  - Source: changed code; user clarified: it is a gap
  - Gap: job `test` robi tylko `make test`, bez Postgresa i bez `TEST_DATABASE_URL`, więc każdy test z `t.Skip("TEST_DATABASE_URL not set")` jest w CI pomijany: `sync_test.go` (cały stos push/pull/entries), `unit_of_work_test.go` (lock, savepoint, snapshot), `entries_store_test.go`, `sync_stores_test.go`, `goals_store_test.go`, `repository_test.go`. Zepsute zapytanie LWW, `server_seq` albo migracja przejdzie na zielono
  - Evidence: `- run: make test` (ci.yml:45); `t.Skip("TEST_DATABASE_URL not set")` (sync_test.go:41, repository_test.go:29)
  - Test:
    - File: `.github/workflows/ci.yml` (job `test` albo nowy job `test-db`), `Makefile` (cel `test-go`)
    - Setup: kontener Postgres w CI (service lub `docker compose up -d --wait db`), zastosowany `apps/api/db/local/00_auth_stub.sql` i `apps/api/db/migrations/*.sql` po kolei (jak `make db-reset`), `TEST_DATABASE_URL=postgres://postgres:<password>@localhost:5432/postgres` przekazany do kontenera Go; użytkownik z prawem `create database` (wymaga tego `freshDatabase`)
    - Steps: `go test -count=1 -v ./...` w CI
    - Expected: w wyjściu zero `SKIP` dla testów z listy wyżej (np. `TestPushThenPullOnAnotherDeviceReturnsEveryCollection`, `TestWriteHoldsTheUsersAdvisoryLockUntilCommit`, `TestRecentsAfterPushKeepsTheTwentyNewest`); job pada, gdy zmienna jest pusta w CI (np. `t.Fatal` zamiast `t.Skip`, gdy ustawione `CI=true`)
  - Risk: najważniejsza ścieżka zapisu danych użytkowników (konflikty, kursor, blokada) nie ma w CI żadnej siatki; regresja wchodzi do `main` niezauważona

- [x] TST2 Strona pull i kursor nie mają testu atomowości na prawdziwym Drift — apps/mobile/lib/sync/application/pull_pages.dart:29 -> fix-test-1.md
  - Area: 4 Data and persistence
  - Kind: missing
  - Type: integration (to, że zapisy źródeł dołączają do transakcji `DriftSyncStateStore`, jest tylko w komentarzu; testy z fake'ami i test samego `atomically` tego nie dowodzą)
  - Source: plan edge case "Aplikacja zabita w trakcie cyklu"
  - Gap: nic nie sprawdza, że gdy zapis wiersza ze strony się nie uda, kursor się nie przesuwa, a wcześniej zapisane wiersze tej strony są wycofane
  - Evidence: `await _state.atomically(() async { await applyChanges(_sources, value.changes); await _state.save(...copyWith(cursor: value.nextCursor)); });` (pull_pages.dart:29-34); `_db.transaction(action)` (drift_sync_state_store.dart, `atomically`)
  - Test:
    - File: apps/mobile/test/sync/infrastructure/pull_pages_drift_test.dart::a page that fails halfway leaves rows and cursor as before
    - Setup: in-memory `AppDatabase` jak w `drift_sync_state_store_test.dart`; `DriftSyncStateStore(db, 'u1')` z `cursor: 3`; prawdziwe `DriftEntriesSyncSource` i `DriftFavoritesSyncSource`; `SyncApi` fake zwracający jedną stronę z poprawnym wpisem `e1` i ulubionym, `nextCursor: 9`; dekorator ulubionych, który w `applyRemote` rzuca `StateError` (po tym, jak wpisy zostały zapisane)
    - Steps: `PullPages(sources: [...], api: api, state: store).call()`
    - Expected: wywołanie rzuca `StateError` (pull_pages.dart nie łapie wyjątków); `(await store.load()).cursor == 3`; tabela `diary_entries` nie zawiera `e1`. Drugi przypadek bez dekoratora: kursor `9`, `e1` w tabeli, `pending == false`
  - Risk: kursor przesunięty bez zapisanych wierszy = trwała utrata danych na telefonie (rekordy nigdy nie zostaną pobrane ponownie)

- [x] TST3 Brak testu izolacji użytkowników dla `/v1/sync/entries` i dla pull ulubionych, ostatnich, produktów — apps/api/internal/sync/sync_test.go:233 -> fix-test-1.md
  - Area: 3 Contracts and APIs
  - Kind: missing
  - Type: integration (poprawność `where user_id = $1` widać tylko w prawdziwym SQL; istniejący `TestAnotherUsersEntryIdIsForbiddenAndLeaksNothing` sprawdza tylko pull wpisów)
  - Source: changed code
  - Gap: `GET /v1/sync/entries` i `Changes` ulubionych, ostatnich, własnych produktów i celów nie mają testu, że użytkownik B nie dostaje danych użytkownika A
  - Evidence: `where user_id = $1 and entry_date between $2::date and $3::date` (entries_store.go:152); `where user_id = $1 and server_seq > $2` (favorites_store.go:111, recents_store.go:118); `where owner_id = $1 and source = 'own' and server_seq > $2` (own_products_store.go:113)
  - Test:
    - File: apps/api/internal/sync/sync_test.go::TestAnotherUsersDataNeverComesBackFromPullOrEntries
    - Setup: `e := newEnv(t)`; `a := e.newUser(t)`, `b := e.newUser(t)`; A pushuje po jednym rekordzie każdej kolekcji (wpis z datą 2026-12-10, własny produkt, ulubiony, ostatni, cele)
    - Steps: B woła `e.pull(t, b, 0, &from)` z `from` = 2026-12-04 i `e.handler.SyncEntries` z `From: "2026-12-01"`, `To: "2026-12-10"`
    - Expected: pull B ma puste `Entries`, `Products`, `Favorites`, `Recents`, nil `Settings`, `NextCursor == 0`, `HasMore == false`; `SyncEntries200JSONResponse` z `Items` pustym i `HasOlder == false`; dla A (kontrola) te same wywołania zwracają po jednym rekordzie
  - Risk: wyciek dzienników jedzenia jednego użytkownika do drugiego po usunięciu warunku `user_id` w refaktorze

### Medium
- [x] TST4 Round trip czterech źródeł (produkty, ulubione, ostatnie, cele) między dwoma telefonami nie jest testowany — apps/mobile/test/products/infrastructure/drift_product_sync_sources_test.dart:276 -> fix-test-1.md
  - Area: 5 Integrations
  - Kind: missing
  - Type: integration (dwie bazy Drift + prawdziwe źródła + prawdziwy `RunSyncCycle`; testy źródeł osobno używają literałów JSON, więc zmiana nazwy pola w `pending()` nie wywali `applyRemote`)
  - Source: plan step 14, 17-19
  - Gap: tylko wpisy mają test "round-trips through pending JSON and applyRemote on another phone" (drift_entries_sync_source_test.dart:313); dla pozostałych kolekcji JSON z `pending()` nigdy nie trafia do `applyRemote` innego telefonu; brak testu ścieżki `server_versions` na prawdziwych źródłach
  - Evidence: `Future<List<SyncRecord>> pending(int limit)` i `Future<void> applyRemote(Map<String, Object?> json)` w `DriftOwnProductsSyncSource`, `DriftFavoritesSyncSource`, `DriftRecentsSyncSource`, `DriftGoalsSyncSource`
  - Test:
    - File: apps/mobile/test/sync/infrastructure/two_phones_round_trip_test.dart::every collection written on phone A shows up on phone B
    - Setup: dwa in-memory `AppDatabase` (A, B) z tym samym `userId`; po 5 prawdziwych źródeł na każdej; wspólny fake `SyncApi` w pamięci (push zapisuje rekordy i przyznaje rosnący `server_seq`, pull oddaje je po kursorze); na A: własny produkt, ulubiony, ostatni, cele (zapis przez repozytoria z `pending=1`)
    - Steps: `RunSyncCycle` telefonu A, potem `RunSyncCycle` telefonu B
    - Expected: B widzi ten sam własny produkt, ulubiony (`watchIsFavorite`), ostatnie i cele (`DriftGoalsRepository.watch`) z `pending == false`; A po push ma `pending == false`. Drugi przypadek: fake zwraca ten rekord w `server_versions` z nowszym `updated_at` → wiersz A zostaje nadpisany wersją serwera
  - Risk: zmiana nazwy lub typu pola w jednym ze źródeł psuje synchronizację tej kolekcji bez żadnego czerwonego testu

- [x] TST5 Wiązanie cyklu życia aplikacji z silnikiem sync nie ma testu — apps/mobile/lib/app/app.dart:61 -> fix-test-1.md
  - Area: 6 User flows
  - Kind: missing
  - Type: unit (test widżetu `LeanTrackerApp` z `EngineHarness`; `setForeground` jest przetestowane osobno w `sync_engine_test.dart`, ale `AppLifecycleListener` w `_SyncLifecycle` nie)
  - Source: plan decision (Q11), analysis "pobieranie przy powrocie aplikacji na pierwszy plan"
  - Gap: nic nie dowodzi, że `paused` -> `resumed` aplikacji wywołuje cykl push→pull
  - Evidence: `onStateChange: (state) => ref.read(syncEngineProvider)?.setForeground(foreground: state == AppLifecycleState.resumed)` (app.dart:61)
  - Test:
    - File: apps/mobile/test/app/app_test.dart::group('sync (FR-013)') `coming back to the foreground runs a sync cycle`
    - Setup: `pumpApp` z `EngineHarness` (zalogowany użytkownik), `final pulls = harness.api.pulls.length`
    - Steps: `tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused)`, potem `...resumed`, `await tester.pumpAndSettle()`
    - Expected: `harness.api.pulls.length == pulls + 1`; po samym `paused` bez zmian
  - Risk: po usunięciu lub zepsuciu listenera drugie urządzenie przestaje widzieć zmiany po powrocie do aplikacji

- [x] TST6 Prawdziwe wiązanie silnika sync per użytkownik (`appOverrides`) nie jest testowane — apps/mobile/lib/app/providers.dart:166 -> fix-test-1.md
  - Area: 5 Integrations
  - Kind: missing
  - Type: integration (`ProviderContainer` + in-memory Drift + fake `SyncApi`; `app_test.dart` nadpisuje wszystkie providery sync fake'ami, więc tego kodu nie dotyka)
  - Source: plan step 22, edge case "Sesja wygasła (401)" i analysis Q19
  - Gap: brak testu, że (a) silnik i źródła są budowane dla bieżącego `userId`, (b) zmiana użytkownika zatrzymuje stary silnik i startuje nowy na własnych wierszach, (c) niewymuszone wylogowanie (wygaśnięcie sesji) nie kasuje lokalnych danych, a ponowne zalogowanie tym samym kontem wysyła `pending`
  - Evidence: `final _syncEngineOfUserProvider = Provider<SyncEngine?>((ref) { ... ..start(); ref.onDispose(engine.dispose); ... })` (providers.dart:166-187); `_syncSourcesProvider` (providers.dart:141)
  - Test:
    - File: apps/mobile/test/app/sync_wiring_test.dart::the sync engine follows the signed-in user
    - Setup: `ProviderContainer(overrides: [...appOverrides(), appDatabaseProvider -> in-memory db, currentUserIdProvider -> sterowalny, restClientProvider/syncApi -> fake])`; w bazie wpis `pending` użytkownika `u1` i wpis `pending` użytkownika `u2`
    - Steps: ustaw `u1`, odczytaj `syncEngineProvider`, poczekaj na cykl; ustaw `null` (wygasła sesja); ustaw `u2`; ustaw `u1`
    - Expected: push dla `u1` zawiera tylko wpis `u1`; po `null` silnik zdisposowany (brak kolejnych wywołań API), wiersze obu użytkowników dalej w bazie; po `u2` push zawiera tylko wpis `u2`; po powrocie `u1` jego `pending` idzie na serwer
  - Risk: wyciek wierszy między kontami albo utrata niewysłanych zmian po wygaśnięciu sesji, bez czerwonego testu

- [x] TST7 Gałęzie błędu wskaźnika sync (`!`) nie są testowane — apps/mobile/lib/sync/presentation/sync_providers.dart:84 -> fix-test-1.md
  - Area: 2 Error and edge paths
  - Kind: missing
  - Type: unit (`ProviderContainer` z fake silnikiem i fake stanem)
  - Source: plan step 21, analysis edge case "Sesja wygasła"
  - Gap: test `an exclamation mark when the server refused changes` pokrywa tylko `failedCount > 0`; gałęzie `problem == failed` i `problem == unauthorized`, ich pierwszeństwo przed kropką (pending) i brak `!` dla `offline` nie mają testu jednostkowego
  - Evidence: `final isError = failed > 0 || problem == SyncOutcome.failed || problem == SyncOutcome.unauthorized;` (sync_providers.dart:84-87)
  - Test:
    - File: apps/mobile/test/sync/presentation/sync_indicator_test.dart::syncIndicatorProvider
    - Setup: `ProviderContainer` z `syncEngineProvider` -> `EngineHarness.engine` i `syncStateStoreProvider` -> `harness.store`; sterowane: `pending`, `problem`, `failedCount`
    - Steps: odczyt `syncIndicatorProvider` dla kolejnych kombinacji
    - Expected: `unauthorized` + `pending 2` -> `SyncIndicator.error`; `failed` -> `error`; `offline` + `pending 1` -> `pending`; `offline` + `pending 0` -> `none`; `failedCount 1` + `pending 0` -> `error`; wszystko czyste -> `none`
  - Risk: wygasła sesja pokazałaby tylko kropkę zamiast `!`, więc użytkownik nie wie, że trzeba się zalogować

- [x] TST8 Sekcja sync w Ustawieniach: stany błędu i postępu bez testu — apps/mobile/lib/sync/presentation/sync_settings_section.dart:34 -> fix-test-1.md
  - Area: 6 User flows
  - Kind: missing
  - Type: unit (widżet z fake silnikiem)
  - Source: plan step 21, analysis ("Nie udało się zsynchronizować 1 zmiany", "Ostatnia synchronizacja: …")
  - Gap: istniejący test sprawdza tylko "Last sync" + "Sync now"; brak testów: `jeszcze nie było`, `failedCount > 0` (tekst błędu), trzy teksty `problem` (offline / failed / unauthorized), przycisk wyłączony z napisem "Syncing…" w trakcie cyklu
  - Evidence: `switch (problem) { SyncOutcome.offline => l10n.syncProblemOffline, SyncOutcome.failed => l10n.syncProblemFailed, SyncOutcome.unauthorized => l10n.syncProblemUnauthorized, ... }` (sync_settings_section.dart:34-39); `label: syncing ? l10n.syncInProgress : l10n.syncNow, onPressed: syncing ? null : ...` (:75)
  - Test:
    - File: apps/mobile/test/sync/presentation/sync_settings_section_test.dart (tag `widget`)
    - Setup: `ProviderScope` z `syncEngineProvider`/`syncStateStoreProvider` z `EngineHarness`, locale `en`
    - Steps: pump `SyncSettingsSection` dla stanów: brak `lastSyncAt`; `failedCount: 1`; `problem` offline/failed/unauthorized; cykl w toku (`api.onPush` czeka na completer)
    - Expected: `Last sync: never` wg `app_en.arb` `syncNeverSynced`; `1 change failed to sync` wg `syncFailedChanges` (en); odpowiednio `syncProblemOffline`/`syncProblemFailed`/`syncProblemUnauthorized` (teksty z `app_en.arb`); w trakcie cyklu przycisk ma etykietę `syncInProgress`, `onPressed == null`, a stuknięcie nie wywołuje kolejnego `pull`
  - Risk: użytkownik nie dowie się, że synchronizacja nie działa, albo zacznie wiele cykli naraz

- [x] TST9 Pull wielu stron na prawdziwej bazie nie jest testowany — apps/api/internal/sync/internal/application/pull.go:43 -> fix-test-1.md
  - Area: 4 Data and persistence
  - Kind: missing
  - Type: integration (scalanie wielu tabel po `server_seq` z `limit` w SQL; testy `pull_test.go` używają fake'ów)
  - Source: changed code
  - Gap: `has_more`, `next_cursor` i ciągłość kursora przy więcej niż 500 rekordach z kilku kolekcji nigdy nie biegną przez prawdziwe `order by server_seq limit`
  - Evidence: `full = full || len(changes) >= limits.SyncPageMax` (pull.go:43); `all, result.HasMore = all[:limits.SyncPageMax], true` (pull.go:56); `order by server_seq limit $3` (entries_store.go:121-122, favorites_store.go:112-113)
  - Test:
    - File: apps/api/internal/sync/sync_test.go::TestPullPagesThroughMoreThanOnePageWithoutSkippingOrRepeating
    - Setup: `e := newEnv(t)`, jeden użytkownik; dwa pushe po 400 wpisów i jeden push 300 ulubionych (limit push 500, `limits.SyncPushMax`), 1100 rekordów w sumie
    - Steps: pętla `e.pull(t, ctx, cursor, nil)` z `cursor = NextCursor` aż `HasMore == false`
    - Expected: każda strona ma ≤ 500 rekordów (`limits.SyncPageMax`); suma po stronach to 1100 unikalnych kluczy bez powtórzeń; ostatni `NextCursor` jest równy największemu `server_seq`; kolejny pull z tym kursorem zwraca 0 rekordów i `HasMore == false`
  - Risk: telefon z dużą historią po aktualizacji gubi lub powtarza rekordy przy pobieraniu

- [x] TST10 Migracja `0007_sync.sql` nie ma testu na bazie z danymi — apps/api/db/migrations/0007_sync.sql:21 -> fix-test-1.md
  - Area: 4 Data and persistence
  - Kind: missing
  - Type: integration (potrzebuje Postgresa; helper `freshDatabase(t, stopBefore)` już istnieje i zatrzymuje się przed wybraną migracją)
  - Source: plan step 3
  - Gap: usuwanie duplikatów ulubionych przed pełnym unique `(user_id, product_key)` i nadanie `server_seq` istniejącym wierszom nie jest sprawdzone na danych sprzed migracji
  - Evidence: `delete from public.favorites f using (select id, row_number() over (partition by user_id, product_key order by (deleted_at is null) desc, updated_at desc, id) as rn from public.favorites) d where f.id = d.id and d.rn > 1;` (0007_sync.sql:21-29)
  - Test:
    - File: apps/api/internal/sync/migration_test.go::TestMigration0007CollapsesDuplicateFavoritesAndStampsExistingRows (albo obok `repository_test.go`, gdzie jest `freshDatabase`)
    - Setup: `freshDatabase(t, "0007_sync.sql")`; użytkownik z: ulubionym `off:111` żywym + tym samym kluczem skasowanym (`deleted_at` ustawione, nowszy `updated_at`), kluczem `off:222` dwa razy skasowanym (różne `updated_at`), jednym wpisem dziennika i jednym recent
    - Steps: zastosuj plik `0007_sync.sql`
    - Expected: dla `off:111` zostaje wiersz żywy; dla `off:222` zostaje wiersz o nowszym `updated_at`; próba wstawienia drugiego wiersza tego klucza kończy się naruszeniem unikalności; każdy istniejący wiersz ma niepusty, unikalny `server_seq`
  - Risk: migracja na realnych danych usuwa żywe ulubione albo zawodzi w połowie (Postgres bez hostowanej instancji dziś, ale to jedyna ścieżka wdrożenia)

### Nice to have
- TST11 Polskie formy liczby mnogiej tekstów sync nie są testowane — apps/mobile/lib/l10n/app_pl.arb:178 (not selected)
  - Area: 6 User flows
  - Kind: missing
  - Type: unit
  - Source: changed code
  - Gap: `syncFailedChanges`, `syncBadgePending`, `signOutUnsentMessage` mają formy `one`/`few`/`many`/`other`; testy sprawdzają tylko angielskie `1`
  - Evidence: `{count, plural, one{... {count} niewysłaną zmianę ...} few{... niewysłane zmiany ...} many{... niewysłanych zmian ...}}` (app_pl.arb:187)
  - Test:
    - File: apps/mobile/test/l10n/sync_plurals_test.dart
    - Setup: `lookupAppLocalizations(const Locale('pl'))`
    - Steps: wywołaj trzy metody dla 1, 2, 5, 22, 25
    - Expected: 1 -> `one`, 2 i 22 -> `few`, 5 i 25 -> `many` (teksty z `app_pl.arb`)
  - Risk: błędna odmiana w komunikacie o utracie danych; kosmetyka

- TST12 Lista store'ów sync składana w dwóch miejscach — apps/api/cmd/api/main.go:56 (not selected)
  - Area: 5 Integrations
  - Kind: missing
  - Type: unit
  - Source: changed code
  - Gap: `main.go` i `sync_test.go::newEnv` budują tę samą listę (`diary.NewSyncStore`, `products.NewSyncStores`, `settings.NewSyncStore`) niezależnie; pominięcie store'a w `main.go` (np. recents) przejdzie wszystkie testy
  - Evidence: `stores := append([]sync.Store{entries}, products.NewSyncStores()...)` (main.go:56-58) vs sync_test.go:48-50
  - Test:
    - File: apps/api/cmd/api/main_test.go::TestEveryCollectionOfTheContractHasAStore
    - Setup: wydzielona funkcja budująca store'y (decyzja `planning`, bo wymaga zmiany kodu produktowego)
    - Steps: zbierz `Collection()` każdego store'a
    - Expected: zbiór równy pięciu kolekcjom kontraktu (`entries`, `products`, `favorites`, `recents`, `settings`)
  - Risk: cicho niesynchronizowana kolekcja

### Area table
| Area | Result |
| --- | --- |
| 1 Business logic | OK, `Clamp`/`Resolve`/`Classify`, okno historii, backoff, odpowiedzi push/pull pokryte tabelami przypadków |
| 2 Error and edge paths | 1 finding (TST7); push: odrzucenia, remis, zegar z przyszłości, duplikaty w paczce, limity 500/1 MB pokryte |
| 3 Contracts and APIs | 1 finding (TST3); handler: 401, 400, brak nulli, mapowanie błędów bez wycieku pokryte |
| 4 Data and persistence | 4 findings (TST1, TST2, TST9, TST10); sklejone stores, LWW, savepoint, advisory lock, migracja Drift v2→v3 pokryte |
| 5 Integrations | 3 findings (TST4, TST6, TST12) |
| 6 User flows | 3 findings (TST5, TST8, TST11); badge, wylogowanie z dialogiem, komunikaty offline dzień/tydzień pokryte |
| 7 Regression | OK, brak poprawek błędów w tym zadaniu w `plan.md`; hang `engine.dispose` w testach naprawiony (E118) |
| 8 Test quality | OK, brak `skip`, `sleep`, `Future.delayed`, losowości, pustych asercji; jedyne pominięcie to bramka DB (TST1) |

### Type map
| Area or flow | Existing | Add | Type |
| --- | --- | --- | --- |
| Zapis SQL sync (Go) | `sync_test.go` i testy store'ów, pomijane w CI | uruchamiać w CI (TST1), izolacja userów (TST3), paginacja (TST9), migracja na danych (TST10) | integration |
| Pull strony + kursor (Dart) | testy z fake'ami, osobno `atomically` | transakcja strona+kursor na Drift (TST2) | integration |
| Dwa telefony, 5 kolekcji (Dart) | round trip tylko wpisów | pending→applyRemote i `server_versions` (TST4) | integration |
| Wiązanie per użytkownik (`providers.dart`) | brak | `ProviderContainer` + Drift in-memory (TST6) | integration |
| Powrót na pierwszy plan | `setForeground` w engine | `AppLifecycleListener` w `LeanTrackerApp` (TST5) | unit (widget) |
| Wskaźnik i sekcja sync | 3 testy badge, 1 sekcja | gałęzie błędu i postępu (TST7, TST8) | unit |
| Telefon A → API → telefon B | brak | nie dodawać: obie połowy pokrywają TST3/TST4/TST9 | e2e (nie proponowane) |

### Not verifiable from the repo
- Czy lokalny `make db-reset` i GoTrue w CI dadzą te same `auth.users` co stub `00_auth_stub.sql`: do sprawdzenia przy wdrożeniu TST1 (log E73 odnotowuje błąd SASL w lokalnym kontenerze GoTrue, środowiskowy).
- Zachowanie `AppLifecycleListener` na prawdziwym urządzeniu (Android/iOS): tylko ręcznie na emulatorze.

### Accepted gaps
- Flutter `integration_test` (e2e dwa urządzenia przez prawdziwe API): użytkownik wybrał pominięcie; `code-quality.md` wymaga wyraźnej zgody, a TST3, TST4 i TST9 pokrywają obie połowy taniej.

### Not covered
- Test `make test-fast`: pominięty jako podzbiór `make test` (uruchomiony raz).
- Coverage: nie ma narzędzia podpiętego w projekcie (brak celu w `Makefile`), więc nie uruchamiane.
- Kod generowany (`lib/gen`, `*.drift.dart`, `internal/gen/openapi`) i migracje Drift wygenerowane (`generated_migrations`) nie były audytowane.
- Flutter `integration_test`: patrz Accepted gaps.

Verdict: changes requested (10 items)
