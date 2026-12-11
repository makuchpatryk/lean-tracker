# Fix: M6 - synchronizacja
Source: tests/tests.md TST1, TST2, TST3, TST4, TST5, TST6, TST7, TST8, TST9, TST10

## Goal
Testy synchronizacji, które dziś są pomijane albo ich nie ma, mają działać w CI. Chodzi o SQL push/pull na prawdziwym Postgresie, atomowość strony pull na Drift, round trip wszystkich kolekcji między dwoma telefonami, wiązanie silnika per użytkownik i stany wskaźnika w UI. Kod produktowy zmienia się w dwóch miejscach: `Makefile` i CI dla testów z bazą oraz publiczny punkt nadpisania `syncApiProvider`.

## Approach
- **[decision]** Testy Go z bazą uruchamia nowy cel `make test-go-db`. Robi to samo lokalnie i w CI:
  - `db-migrate`: `docker compose up -d --wait db`, potem stub auth i migracje po kolei, jak `db-reset`, ale bez `make up` i GoTrue,
  - `test-go-db`: `GO_RUN` z `--network host`, `TEST_DATABASE_URL=postgres://postgres:postgres@localhost:54322/postgres?sslmode=disable` (hasło lokalne z `compose.yaml`, nie sekret) i `REQUIRE_TEST_DB=1`.

  CI dostaje osobny job `test-db`, który woła `make db-migrate test-go-db`. Rejected: service container w samym YAML; dołożenie bazy do `make test`. (Q30)
- **[decision]** Wspólny helper testowy `apps/api/internal/platform/testdb` z `URL(t)`. Pusty URL lokalnie oznacza `t.Skip`. Gdy `REQUIRE_TEST_DB=1`, pusty URL oznacza `t.Fatal`. Pięć plików z własnym `os.Getenv("TEST_DATABASE_URL")` przechodzi na helper. Rejected: warunek kopiowany do każdego pliku; brak wymuszenia. (Q31)
- **[decision]** `_syncApiProvider` w `app/providers.dart` staje się publicznym `syncApiProvider`, punktem nadpisania jak inne porty (AD9). Test wiązania nadpisuje go `FakeSyncApi`. Rejected: fałszywy `HttpClientAdapter` w Dio. (Q32)
- **[decision]** Test migracji `0007_sync.sql` stoi obok testu `0006` w `products/internal/infrastructure` i używa istniejącego `freshDatabase(t, stopBefore)`. Rejected: przeniesienie `freshDatabase` do `testdb`. (Q33)
- **[fit]** `Makefile` zostaje jedynym źródłem obrazów i komend narzędzi (code-quality: single sources). Testy mobile leżą w `test/<moduł>/`, używają fake'ów zamiast mocków i nie mają sleepów (code-quality: Tests). E2e (`integration_test`) nie jest dodawane: tests.md, Accepted gaps. (Q30, Q31)
- **[trade-off]** `--network host` zamiast sieci compose: prościej i bez zależności od nazwy projektu compose, ale tylko na Linuksie (CI ubuntu i host dewelopera). (Q34)

## Steps
1. [x] `apps/api/internal/platform/testdb/testdb.go`: `func URL(t testing.TB) string`. Zwraca `TEST_DATABASE_URL`. Gdy zmienna jest pusta: `t.Fatal("TEST_DATABASE_URL not set but REQUIRE_TEST_DB=1")`, jeśli `REQUIRE_TEST_DB=1`, inaczej `t.Skip("TEST_DATABASE_URL not set")`. Plus `testdb_test.go` z trzema przypadkami (ustawiony URL, skip, fatal) na fake'u `testing.TB`. (TST1)
2. [x] Przepiąć na `testdb.URL(t)` pięć helperów: `sync/sync_test.go` (`newEnv`), `sync/internal/infrastructure/unit_of_work_test.go`, `diary/internal/infrastructure/entries_store_test.go`, `settings/internal/infrastructure/goals_store_test.go`, `products/internal/infrastructure/repository_test.go` (`freshDatabase`). Po zmianie żaden plik nie czyta `TEST_DATABASE_URL` sam. (TST1)
3. [x] `Makefile`: cele `db-migrate` i `test-go-db` jak w Approach, dopisane do `.PHONY`. Komentarz, że `--network host` wymaga Linuksa. `db-reset` może wołać `db-migrate`, żeby lista migracji była w jednym miejscu. (TST1)
4. [x] `.github/workflows/ci.yml`: job `test-db` (ubuntu, `timeout-minutes: 30`, cache `.cache` jak w `test`), krok `make db-migrate test-go-db`. Job `test` zostaje bez bazy. (TST1)
5. [x] `apps/api/internal/sync/sync_test.go::TestAnotherUsersDataNeverComesBackFromPullOrEntries`. A pushuje po jednym rekordzie każdej kolekcji (wpis 2026-12-10, własny produkt, ulubiony, ostatni, cele). B: `pull(0, from=2026-12-04)` i `SyncEntries(2026-12-01..2026-12-10)`. Dla B: puste `Entries`/`Products`/`Favorites`/`Recents`, `Settings == nil`, `NextCursor == 0`, `HasMore == false`; `Items` puste i `HasOlder == false`. Kontrola: te same wywołania dla A zwracają po jednym rekordzie. (TST3)
6. [x] `apps/api/internal/sync/sync_test.go::TestPullPagesThroughMoreThanOnePageWithoutSkippingOrRepeating`. Jeden użytkownik, pushe 400 + 400 wpisów i 300 ulubionych, każdy ≤ `limits.SyncPushMax`. Pętla pull po `NextCursor` aż `HasMore == false`. Każda strona ma ≤ `limits.SyncPageMax` rekordów. Wychodzi 1100 unikalnych kluczy bez powtórzeń. Pull z ostatnim kursorem zwraca 0 rekordów i `HasMore == false`. (TST9)
7. [x] `apps/api/internal/products/internal/infrastructure/migration_0007_test.go::TestMigration0007CollapsesDuplicateFavoritesAndStampsExistingRows`. Setup: `freshDatabase(t, "0007_sync.sql")`, ulubiony `off:111` żywy plus nowszy skasowany duplikat, `off:222` dwa razy skasowany z różnym `updated_at`, jeden wpis dziennika i jeden recent. Po zastosowaniu `0007_sync.sql`: `off:111` zostaje żywy, `off:222` zostaje w nowszej wersji, drugi insert tego samego klucza łamie unique `favorites_user_key_key`, a każdy istniejący wiersz ma niepusty i unikalny `server_seq`. (TST10)
8. [x] `apps/mobile/test/sync/infrastructure/pull_pages_drift_test.dart`. In-memory `AppDatabase`, `DriftSyncStateStore(db, 'u1')` z `cursor: 3`, prawdziwe `DriftEntriesSyncSource` i `DriftFavoritesSyncSource`, `FakeSyncApi` z jedną stroną (`e1` + ulubiony, `nextCursor: 9`). Przypadek awarii: dekorator ulubionych rzuca `StateError` w `applyRemote`. Wtedy `PullPages.call()` rzuca `StateError`, kursor zostaje `3`, a `e1` nie ma w `diary_entries`. Przypadek bez awarii: kursor `9`, `e1` zapisany z `pending == false`. (TST2)
9. [x] `apps/mobile/test/sync/support/fake_sync_server.dart`: wspólny w pamięci `SyncApi` dla wielu telefonów. Push zapisuje rekordy per kolekcja i klucz z rosnącym `seq`, stosuje LWW po `updated_at` i może dodać rekord do `server_versions`. Pull oddaje rekordy po kursorze. Entries zwraca zakres. Bez logiki poza tym, czego potrzebują TST4 i TST6. (TST4, TST6)
10. [x] `apps/mobile/test/sync/infrastructure/two_phones_round_trip_test.dart`. Dwa in-memory `AppDatabase` (A, B), ten sam `userId`, po 5 prawdziwych źródeł, `RunSyncCycle` na `FakeSyncServer`. Na A zapis przez repozytoria: własny produkt, ulubiony, ostatni, cele. Po cyklu A i cyklu B, B widzi produkt (`findOwn`), ulubiony (`watchIsFavorite`), ostatni (`watchRecents`) i cele (`DriftGoalsRepository.watch`), wszystko z `pending == false`, a A ma `pending == false`. Drugi przypadek: serwer oddaje rekord w `server_versions` z nowszym `updated_at` i wiersz A zostaje nim nadpisany. (TST4)
11. [x] `apps/mobile/lib/app/providers.dart`: `_syncApiProvider` → publiczny `syncApiProvider` z komentarzem punktu nadpisania (AD9). Wszystkie użycia w pliku przepięte. (TST6)
12. [x] `apps/mobile/test/app/sync_wiring_test.dart`. `ProviderContainer(overrides: [...appOverrides(), appDatabaseProvider → in-memory, authGatewayProvider → FakeAuthGateway z sterowanym currentUserId, syncApiProvider → FakeSyncServer])`. W bazie po wpisie `pending` dla `u1` i `u2`. Przebieg: `u1` → odczyt `syncEngineProvider` i oczekiwanie na cykl (`await engine.syncNow()`, bez sleepów); `null` (`emit(signedOut)`); `u2`; `u1`. Oczekiwane: pierwszy push zawiera tylko wpis `u1`; po `null` nie ma kolejnych wywołań API, a wiersze obu użytkowników zostają w bazie; push dla `u2` zawiera tylko jego wpis; po powrocie `u1` nie ma błędu i nic nie jest wysyłane podwójnie. (TST6)
13. [x] `apps/mobile/test/app/app_test.dart`, grupa `sync (FR-013)`, test `coming back to the foreground runs a sync cycle`. `pumpApp` z `EngineHarness`, `pulls = harness.api.pulls.length`. `tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused)` i `pumpAndSettle` nie zmieniają liczby. Potem `resumed` i `pumpAndSettle` dają `pulls + 1`. (TST5)
14. [x] `apps/mobile/test/sync/presentation/sync_indicator_test.dart`. `ProviderContainer` z `syncEngineProvider`/`syncStateStoreProvider` z `EngineHarness`. Przypadki `syncIndicatorProvider`:
    - `unauthorized` + pending 2 → `error`,
    - `failed` → `error`,
    - `offline` + pending 1 → `pending`,
    - `offline` + pending 0 → `none`,
    - `failedCount 1` + pending 0 → `error`,
    - czysto → `none`. (TST7)
15. [x] `apps/mobile/test/sync/presentation/sync_settings_section_test.dart` (tag `widget`, locale `en`). `SyncSettingsSection` w `ProviderScope` z `EngineHarness`. Przypadki:
    - brak `lastSyncAt` → tekst `syncNeverSynced`,
    - `failedCount: 1` → `syncFailedChanges(1)`,
    - `problem` offline / failed / unauthorized → `syncProblemOffline` / `syncProblemFailed` / `syncProblemUnauthorized`,
    - cykl w toku (`api.onPush` czeka na `Completer`) → etykieta `syncInProgress`, `onPressed == null`, stuknięcie nie dodaje `pull`.

    Teksty brać z `AppLocalizations`, nie z literałów. (TST8)
16. [x] Uruchomić `make lint`, `make test` i `make db-migrate test-go-db`. Wszystko zielone. W `go test -v` testów DB nie ma żadnego `SKIP`. (TST1-TST10)

## Edge cases and risks
- `REQUIRE_TEST_DB=1` bez bazy → testy padają `t.Fatal` zamiast cicho przechodzić. To zamierzone, bo w CI zmienna zawsze idzie razem z `db-migrate`. (Q31)
- Pakiety Go testują się równolegle na jednej bazie. Testy na wspólnej bazie (`openDB`) tworzą własnych użytkowników i sprzątają ich w `t.Cleanup`. `freshDatabase` tworzy osobną bazę. Test TST9 (1100 rekordów) dostaje własnego użytkownika, więc nie koliduje z innymi. (Q30)
- `db-migrate` na bazie, która już ma migracje (lokalny wolumen), pada na `create sequence`. Lokalnie najpierw `make db-reset` albo `docker compose down -v`. W CI baza jest zawsze świeża. Komentarz w `Makefile`. (Q30)
- Test wiązania (krok 12) startuje prawdziwy `SyncEngine` z `TimerScheduler`. Cykl czeka przez `syncNow()`, a debounce nie jest potrzebny, bo nie ma czekania na timer. `container.dispose()` w `tearDown` zatrzymuje silnik, inaczej run wisi (lekcja z E118). (Q32)
- **[risk]** `--network host` nie działa pewnie na Docker Desktop (macOS/Windows), więc `test-go-db` tam padnie. Akceptowane: CI i dev są na Linuksie, a ograniczenie opisuje komentarz w `Makefile`. (Q34)
- **[risk]** Job `test-db` wydłuża CI (pull obrazu `supabase/postgres`). Działa równolegle z `test`, a cache `.cache` dzieli z innymi jobami. (Q30)

## Tests
- `testdb_test.go` w `apps/api/internal/platform/testdb/`: krok 1 (Q31)
- Go DB: kroki 5, 6, 7 w `sync_test.go` i `migration_0007_test.go`, uruchamiane przez `make test-go-db` w CI (Q30, Q33)
- Dart: kroki 8, 10, 12-15 w `apps/mobile/test/sync/**` i `apps/mobile/test/app/` (Q32)
- For the `test` stage: nowa runda audytu weryfikuje TST1-TST10; e2e dwóch urządzeń dalej poza zakresem (tests.md, Accepted gaps)

## Done when
- `make lint` i `make test` są zielone.
- `make db-migrate test-go-db` jest zielone lokalnie, a w wyjściu `-v` nie ma `SKIP` dla testów z bazą.
- Job CI `test-db` jest zielony na PR, a bez bazy pada, zamiast pomijać testy.
- Nowe testy TST2-TST10 istnieją i spełniają kontrakty z `tests/tests.md`.
