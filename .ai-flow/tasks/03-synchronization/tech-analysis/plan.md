# M6 - synchronizacja

## Goal
Telefon zostaje local-first. Wpisy, własne produkty, ulubione, ostatnie i cele synchronizują się z API przez generyczny protokół push/pull z kursorem serwera i LWW po `updated_at`. Dzięki temu dane przetrwają zmianę telefonu i są wspólne na wielu urządzeniach. Nowe urządzenie od razu dostaje 7 dni, a resztę historii dociąga w tle.

## Approach
- **[decision]** Kontrakt sync to para endpointów `POST /v1/sync/push` (paczka wielu typów, wynik per rekord) i `GET /v1/sync/pull?cursor=` (zmiany od kursora serwera, stronicowane). Do tego `GET /v1/sync/entries?from=&to=` dla starszej historii. Rejected: endpointy per zasób; jeden endpoint push+pull. (Q1, Q12)
- **[decision]** Kursorem pull jest globalna sekwencja Postgres `sync_seq`, zapisywana w kolumnie `server_seq` przy każdym zapisie. Push jednego usera jest serializowany przez `pg_advisory_xact_lock`, więc kolejność commitów nie tworzy luk. Rejected: czas serwera z zakładką. (Q2)
- **[decision]** Niewysłane zmiany na telefonie oznacza flaga `pending` w wierszu każdej syncowalnej tabeli. Rejected: outbox w module sync; porównanie czasów. (Q3)
- **[decision]** Body push i pull to osobne tablice typowane `{entries, products, favorites, recents, settings?}`. Pull dodaje `next_cursor` i `has_more`. Rejected: `oneOf` z dyskryminatorem; generyczny envelope. (Q4)
- **[decision]** API dostaje moduł `sync` (transport, use case'y Push/Pull/Entries, reguły `clamp` i `resolve` w `domain`). Store'y kolekcji implementują moduły-właściciele: nowy `diary` (wpisy), `products` (own, favorites, recents) i `settings` (cele). Port jest zadeklarowany w publicznym pakiecie `internal/sync`. Rekord to `{Key, UpdatedAt, DeletedAt, Payload json.RawMessage}`, właściciel dekoduje i waliduje payload. `cmd/api` wstrzykuje store'y. (Q5)
- **[decision]** LWW jest czystą funkcją w `sync/domain`. Push działa w jednej transakcji na paczkę z advisory lockiem usera: odczyt zapisanych stampów po kluczach, decyzja w Go, zapis każdego rekordu w SAVEPOINT. Rejected: warunkowy upsert w SQL. (Q6)
- **[decision]** Recents: LWW po `last_used_at` (przyciętym do czasu serwera). Serwer po push trzyma 20 najnowszych (hard delete reszty w tej samej transakcji). Telefon po pull przycina do 20 tak samo. Bez tombstone'ów. (Q7)
- **[decision]** Tożsamością ulubionego w sync jest `(user_id, product_key)`, a `id` jest tylko przenoszone. Na serwerze jest jeden wiersz na klucz. Na telefonie toggle reużywa wiersza klucza, a pull nadpisuje po kluczu. Rejected: deterministyczne UUIDv5. (Q8)
- **[decision]** Cele żyją lokalnie: Drift `user_settings` z `updated_at` i `pending` jest źródłem prawdy, a sync przenosi je jak resztę. `GET/PUT /v1/settings`, `ApiGoalsRepository`, `CachingGoalsRepository` i cache celów są usuwane. Rejected: zostawić `/v1/settings` obok sync. (Q9)
- **[decision]** Własne produkty zapisują się tylko lokalnie z `pending`, a push przez sync waliduje (`ValidateOwn`, unikalny barcode). `POST /v1/products` oraz `PUT/DELETE /v1/products/{id}` znikają razem z `ProductsApi.push/delete` i use case'ami API. Search i barcode zostają. (Q10)
- **[decision]** `SyncEngine` uruchamia sync w trzech sytuacjach:
  - push z debounce ~1 s, gdy zmieni się liczba `pending` (Drift watch),
  - pełny cykl push→pull przy starcie, przy resume (`AppLifecycleListener`) i po „Synchronizuj teraz”,
  - ponowienie nieudanego cyklu z backoffem 2→20 s, tylko gdy aplikacja jest na pierwszym planie.

  Jeden cykl naraz (single-flight). Bez nowej zależności. Rejected: `connectivity_plus`. (Q11)
- **[decision]** Historia na nowym urządzeniu:
  - pierwszy pull to `cursor=0&entries_from=<dziś-6>`,
  - backfill w tle idzie wstecz paczkami po 30 dni przez `/v1/sync/entries`, aż `has_older=false`,
  - dzień lub tydzień na żądanie pobiera ten sam endpoint.

  Telefon trzyma w module `sync` stan `historyFrom` i `historyComplete` oraz tabelę pobranych dni. Diary i summary pytają przez własne porty (AD3). (Q12)
- **[decision]** Drift v3 ustawia `pending=1` dla istniejących wpisów, own products, ulubionych i recents. Cache celów dostaje `updated_at=epoch` i `pending=0`. Migracja zapisuje w `sync_state` flagę pełnego pull bez okna dat, po którym `historyComplete=true`. Rejected: okno 7 dni po aktualizacji. (Q13)
- **[decision]** Wylogowanie orkiestrują use case'y modułu `sync`:
  - `PrepareSignOut` robi cykl i zwraca liczbę `pending`,
  - `WipeUserData` robi `clear()` wszystkich źródeł i stanu sync w jednej transakcji.

  `app/` składa kolejność: prepare → dialog przy N>0 → wipe → `SignOut`. Rejected: orkiestracja w `app/`. (Q14)
- **[decision]** Wskaźnik to Material `Badge` na zakładce Ustawienia w `ShellScaffold` (kropka = pending, `!` = błąd). W Ustawieniach jest „Ostatnia synchronizacja: …”, tekst błędu i „Synchronizuj teraz”. Rejected: ikona w nagłówku Dziennika. (Q15)
- **[decision]** Odpowiedź push to 200 z `rejected:[{collection, key, code}]` i typowanymi `server_versions`. Te wersje to rekordy, przy których serwer zatrzymał swoją (przegrany LWW, odrzut z istniejącym rekordem, przycięty czas). Reszta jest przyjęta. Limit to 500 rekordów na request, telefon dzieli na paczki. (Q17, Q20)
- **[decision]** `server_seq` jest podbijany jawnie (`server_seq = nextval('sync_seq')`) w każdym upsercie store'ów. Rejected: trigger. (Q18)
- **[decision]** Port `SyncSource` na telefonie: `collection`, `watchPendingCount()`, `pending(limit)` → `SyncRecord{key, updatedAt, json}`, `pendingKeys()`, `markSynced(key, updatedAt)`, `applyRemote(json)`, `discard(key)`, `clear()`. Implementuje go `DriftXSyncSource` w `infrastructure` modułu, który mapuje wiersz na JSON kontraktu (modele z `lib/gen`) i waliduje wejście. `app/` rejestruje listę źródeł. Rejected: mosty w `app/`. (Q19, Q22, Q25)
- **[decision]** Własny produkt usunięty albo odrzucony ukrywa klucz `own:{id}` w ulubionych, ostatnich i wyszukiwaniu lokalnym przy odczycie. Dzieje się to tylko wtedy, gdy lokalny wiersz own product ma `deleted_at`. Odrzucony own product bez wersji serwera dostaje lokalny tombstone (`deleted_at`, `pending=0`), a nie fizyczne usunięcie. (Q21, Q22)
- **[decision]** `GoalsStatus` wynika z pierwszego pull:
  - lokalne cele są → `saved`,
  - brak celów i pull zakończony → `missing`,
  - pull trwa → `unknown`,
  - pull nieudany → `unavailable` (istniejący `StartScreen`, ponowienie powtarza pull).

  `redirectFor` się nie zmienia. Rejected: osobny ekran pobierania. (Q23)
- **[decision]** Rekord z pull, który lokalnie jest `pending`, jest pomijany (filtr po `pendingKeys()` w `sync/application`). LWW jest tylko na serwerze, a zwycięzca wraca w `server_versions`. Rejected: LWW także na telefonie. (Q25)
- **[decision]** Remis `updated_at` po przycięciu: wygrywa serwer, wiersz i `server_seq` bez zmian, a rekord liczy się jako przyjęty (`markSynced`). (Q27)
- **[fit]** AD4: `sync` nie importuje modułów. Moduły importują publiczny plik `lib/sync/sync.dart` (typ `SyncSource`), a w Go publiczny pakiet `internal/sync` (typ `Store`). Adaptery tworzy tylko composition root. (Q5, Q19)
- **[fit]** AD3: diary i summary deklarują własne porty dostępności dni (`DayHistory`, `WeekHistory`). `app/` podłącza je do `EnsureDays` z sync. (Q12)
- **[fit]** AD6: limity 500 rekordów na push i 500 na stronę pull są w kontrakcie (`maxItems`) i w lustrzanych `kernel/limits`. AD11: fasady Go budują własne adaptery z uchwytu bazy. AD12: tabele sync należą do modułu `sync`, `app/database.dart` je tylko listuje. (Q4, Q5, Q17)
- **[fit]** code-quality: reguły LWW, clamp, remisu, okna historii i backoffu są w `domain`/`application`. SQL ma tylko bound parametry i jawne kolumny. Migracja jest forward-only (`0007`). (Q6, Q18, Q29)
- **[trade-off]** Usunięcie `/v1/settings` i CRUD `/v1/products` zamiast trzymania dwóch ścieżek zapisu: jedna ścieżka (DRY, YAGNI) kosztem większego zakresu zmian w kodzie M2/M4. Bezpieczne, bo API nie jest nigdzie hostowane (D-61). (Q9, Q10, Q28)
- **[trade-off]** Backfill działa tylko przy otwartej aplikacji (bez pluginu background tasks). Wystarcza przy małej skali (NFR-007). (Q28)
- **[docs to update]** `architecture.md`: zamknąć „Open item: M6” nowym AD16 (SyncSource, kontrakt push/pull/entries, `server_seq`, advisory lock). W tabeli modułów API `diary` dostaje zachowanie, favorites/recents trafiają do `products` w API. Dodać `lib/sync/` w layout. (Q16)
- **[docs to update]** `prd.md`:
  - D-77 w Decisions Log: cele offline, usunięcie `/v1/settings` i CRUD `/v1/products`, protokół sync, tożsamość ulubionego po kluczu,
  - D-73 i D-75 oznaczone jako superseded przez D-77,
  - §13: kolumna `server_seq` w tabelach syncowalnych, `user_settings` i `favorites` unique `(user_id, product_key)`. (Q16)

## Steps
1. [x] Przed jakąkolwiek zmianą tabel zapisać dump schematu Drift v2 (`drift_dev schema dump` → `apps/mobile/drift_schemas/drift_schema_v2.json`), skonfigurować w `build.yaml`/Makefile generowanie helperów testów migracji do `apps/mobile/test/app/generated_migrations/`.
2. [x] `apps/api/openapi.yaml` (wersja 0.4.0):
   - usunąć `/v1/settings`, `POST /v1/products` i `PUT/DELETE /v1/products/{id}` oraz schematy `Settings`, `ProductInput`, `ProductCreate` i kod `SETTINGS_NOT_FOUND`,
   - dodać `POST /v1/sync/push` (`SyncPush` → `SyncPushResult{rejected:[SyncRejection], server_versions: SyncChanges}`, 400/401/500),
   - dodać `GET /v1/sync/pull` (`cursor` int64 ≥0, opcjonalnie `entries_from` date → `SyncChanges` + `next_cursor`, `has_more`),
   - dodać `GET /v1/sync/entries` (`from`, `to` date, `after` keyset → `SyncEntryPage{items, next_after?, has_older}`),
   - dodać schematy `SyncEntry`, `SyncOwnProduct`, `SyncFavorite`, `SyncRecent`, `SyncSettings` (pola jak PRD §13 + `updated_at`, `deleted_at`) z `maxItems: 500`.

   Potem `make sync-contract`, `make gen`.
3. [x] `apps/api/db/migrations/0007_sync.sql`:
   - `create sequence sync_seq`,
   - `server_seq bigint not null default nextval('sync_seq')` w `user_settings`, `products`, `diary_entries`, `favorites`, `recents`,
   - indeksy `(user_id, server_seq)` i `(owner_id, server_seq) where source='own'`,
   - w `favorites` zamiana partial unique na pełny unique `(user_id, product_key)`.

   Sprawdzić przez `make db-reset`.
4. [x] Go `internal/sync/internal/domain`:
   - `Clamp(updatedAt, now)`,
   - `Resolve(incoming, stored *Stamp) Decision` (Apply / KeepServer / Unchanged przy remisie),
   - klasyfikacja wyniku (accepted / server_version / rejected),
   - typ `Record{Key, UpdatedAt, DeletedAt, Payload}`.

5. [x] Go `internal/sync/sync.go` (publiczny pakiet):
   - port `Store` (`Collection()`, `Decode(payload) (Record, error)` z walidacją właściciela, `Stamps(ctx, q, userID, keys)`, `Put(ctx, q, userID, rec)`, `Changes(ctx, q, userID, afterSeq, limit, entriesFrom)`, opcjonalny `AfterPush(ctx, q, userID)`),
   - typ `Querier` związany z transakcją,
   - kody odrzutu `VALIDATION_ERROR`, `DUPLICATE_BARCODE`, `FORBIDDEN`.
6. [x] Go nowy moduł `internal/diary`:
   - `domain` z walidacją wpisu: BR-003 ilość 0.1–10000 z jednym miejscem po przecinku, BR-005 posiłek, BR-006 jednostka/serving, `base_unit`, wymagane pola snapshotu,
   - `infrastructure` z `EntriesStore`: SQL `select ... for update` po id, upsert z `server_seq = nextval`, wiersz innego usera → `FORBIDDEN`, `Changes` z `entries_from`, zapytanie zakresu dat z keyset `(entry_date, id)` i `has_older`,
   - fasada `diary.NewSyncStore(db)`.

7. [x] Go `internal/products`:
   - `OwnProductsStore`: `ValidateOwn`, obcy lub OFF id → `FORBIDDEN`, unikalny barcode → `DUPLICATE_BARCODE` z wersją serwera, gdy rekord istnieje,
   - `FavoritesStore`: klucz `product_key`, jeden wiersz na klucz,
   - `RecentsStore`: stamp = `last_used_at`, `AfterPush` przycina do 20, bez `deleted_at`,
   - usunąć `CreateOwn/UpdateOwn/DeleteOwn`, ich handlery i `ErrIDTaken`, jeśli nie ma callera,
   - fasada `products.NewSyncStores(db)`.

8. [x] Go `internal/settings`: usunąć `GetGoals/SaveGoals`, transport i `ErrNotFound`, jeśli nie ma callera. Dodać `GoalsStore` (walidacja BR-003, klucz = user, upsert z `server_seq`) i fasadę `settings.NewSyncStore(db)`.
9. [x] Go `internal/sync/internal/application`:
   - `Push`: transakcja z `pg_advisory_xact_lock(hashtext(user_id))` przez port `UnitOfWork`, `Decode` → `Clamp` → `Stamps` → `Resolve` → `Put` w SAVEPOINT per rekord, `AfterPush`, budowa `rejected` i `server_versions`,
   - `Pull`: merge `Changes` ze store'ów po `server_seq`, cięcie do limitu, `next_cursor`, `has_more`,
   - `Entries`: deleguje do store'u wpisów.

10. [x] Go `internal/sync/internal/infrastructure`: `UnitOfWork` na `pgxpool` (tx, advisory lock, `tx.Begin()` jako savepoint). `internal/sync/internal/transport`: handler strict server, mapowanie typowanych tablic ↔ `Record`, `user_id` tylko z `requestuser`, limity 500 → 400 `VALIDATION_ERROR`. `internal/kernel/limits`: stałe sync z testem kontraktu (AD6).
11. [x] Go `cmd/api`: zbudować store'y przez fasady i `sync.New(pool, clock, stores...)`, osadzić `sync.Handler` w `apiServer`, usunąć `settings.Handler`. `http.MaxBytesReader` 1 MB dla `/v1/sync/push` (middleware w `httpapi`). Uruchomić `make lint-go test-go`.
12. [x] Dart `lib/kernel/limits/limits.dart`: limity sync (500 push, 500 strona).
13. [x] Dart `lib/sync/domain/`:
    - `SyncState` (`cursor`, `lastSyncAt`, `historyFrom`, `historyComplete`, `fullPullPending`, `initialPullDone`, `failedCount`),
    - reguła `isDayLocal(date, state, fetchedDays)`,
    - harmonogram backoffu (2→20 s),
    - okno startowe (dziś-6, BR-004),
    - wyliczenie paczek 30 dni wstecz.

14. [x] Dart `lib/sync/application/`:
    - porty `SyncSource`, `SyncApi` (push/pull/entries, wyniki jako wartości: ok / offline / unauthorized / failed) i `SyncStateStore`,
    - use case `RunSyncCycle`: push paczkami po 500, `markSynced` / `applyRemote(server_versions)` / `discard` dla odrzutów bez wersji i licznik błędów, potem pull stronami z pomijaniem `pendingKeys` i zapisem kursora per strona,
    - use case'y `InitialPull` (okno albo pełny pull po migracji), `BackfillHistory`, `EnsureDays`, `PrepareSignOut`, `WipeUserData`,
    - `SyncEngine` (debounce, single-flight, backoff z wstrzykniętym `Clock`/delay, stop po unauthorized).

15. [x] Dart `lib/sync/infrastructure/`:
    - tabele Drift `sync_state` (PK `user_id`) i `sync_fetched_days` (`user_id`, `date`),
    - `DriftSyncStateStore`,
    - `ApiSync` na wygenerowanym kliencie (mapowanie Dio: brak sieci/timeout → offline, 401 → unauthorized).

16. [x] Drift v3 w tabelach modułów:
    - `pending` bool w `diary_entries`, `own_products`, `favorites`, `recents`,
    - `favorites_user_key_idx` jako unique,
    - `CachedGoals` przemianowane na `LocalGoals` (tabela `user_settings`) z `updatedAt` i `pending`.

    `app/database.dart`: `schemaVersion = 3`, nowe tabele sync, `onUpgrade from < 3`:
    - dodanie kolumn (`pending` default 1, a dla celów 0 i `updated_at` = epoch),
    - zwinięcie duplikatów ulubionych do najnowszego wiersza klucza przed utworzeniem unique,
    - wstawienie `sync_state(fullPullPending=1)` dla każdego `user_id` z istniejącymi danymi.

    `make gen-dart`, dump `drift_schema_v3.json`.
17. [x] diary:
    - `DriftEntryRepository.save/saveAll` ustawiają `pending=1`,
    - nowy `DriftEntriesSyncSource` (JSON `SyncEntry` ↔ wiersz, walidacja wejścia, `markSynced` tylko gdy `updated_at` bez zmian, `discard` = delete, `clear`),
    - port `DayHistory` (`ensureDay(date)` → available / offlineMissing) i komunikat „Brak połączenia — ten dzień nie jest jeszcze na urządzeniu” zamiast wierszy i sum w `diary_screen.dart`,
    - eksport w `diary.dart`.

18. [x] products:
    - `saveOwn`, `toggle` (reużywa wiersza klucza zamiast wstawiać nowy) i `record` ustawiają `pending=1`,
    - `CreateOwn/EditOwn/DeleteOwn` bez `ProductsApi`; `ProductsApi` traci `push/delete`; `ApiProducts` sprzątnięty,
    - źródła `DriftOwnProductsSyncSource` (`discard` = lokalny tombstone `pending=0`), `DriftFavoritesSyncSource` (klucz = `product_key`, `applyRemote` nadpisuje po kluczu) i `DriftRecentsSyncSource` (`applyRemote` + trim do 20),
    - filtr `own:{id}` z lokalnym tombstone w `watchFavorites`, `watchIsFavorite`, `watchRecents` i `DriftLocalProducts.search/byBarcode`,
    - eksport w `products.dart`.

19. [x] settings:
    - nowy `DriftGoalsRepository` (`load`/`watch` z lokalnego wiersza, `save` zapisuje lokalnie z `updatedAt` z `Clock` i `pending=1`),
    - `GoalsRepository` dostaje `watch()`; `goalsProvider` jako stream,
    - usunąć `ApiGoalsRepository`, `CachingGoalsRepository`, `GoalsCache`, `DriftGoalsCache`, `goals_error_mapping.dart` oraz `GoalsOffline` i `GoalsRejected`,
    - `DriftGoalsSyncSource`,
    - eksport w `settings.dart`.

20. [x] summary: port `WeekHistory` (`ensureRange(from, to)`) i komunikat offline zamiast wykresu, gdy brakuje dni (bez częściowych sum). Eksport.
21. [x] Dart `lib/sync/presentation/`:
    - `sync_providers.dart` (stan, liczba pending i błędów),
    - `SyncBadge` (kropka / `!`, `Semantics`),
    - `SyncSettingsSection` („Ostatnia synchronizacja: …”, „Nie udało się zsynchronizować N zmian”, „Synchronizuj teraz”),
    - dialog wylogowania („Masz N niewysłanych zmian. Wylogowanie bez sync je usunie”, Anuluj / Wyloguj mimo to),
    - publiczny `lib/sync/sync.dart`,
    - klucze ARB PL/EN z liczbą mnogą w `lib/l10n/*.arb`.

22. [x] `app/`:
    - `database.dart` listuje tabele sync,
    - `providers.dart` rejestruje 5 źródeł, `ApiSync`, `DriftSyncStateStore` i `SyncEngine` per `currentUserId` (dispose przy zmianie usera), uruchamia `AppLifecycleListener` (resume → cykl) i `InitialPull`/`BackfillHistory` po zalogowaniu,
    - adaptery `DayHistory`/`WeekHistory` → `EnsureDays`,
    - `goalsStatusProvider` z lokalnych celów + stanu pierwszego pull, a retry `StartScreen` ponawia pull,
    - `router.dart` `onSignOut`: `PrepareSignOut` → dialog przy N>0 → `WipeUserData` → `SignOut`,
    - `ShellScaffold` z `SyncBadge` na Ustawieniach, `SettingsScreen` z `SyncSettingsSection`.

23. [x] Docs:
    - `.ai-flow/docs/architecture.md`: AD16, tabela modułów, layout `lib/sync/` i `internal/sync`, `internal/diary`, usunięcie „Open item M6”,
    - `.ai-flow/docs/prd.md`: D-77, D-73/D-75 superseded, §13 `server_seq` i unique.
24. [x] `make gen`, `make check-contract`, `make lint`, `make test` (oraz `make test-go` z `TEST_DATABASE_URL` po `make db-reset`). Wszystko zielone.

## Edge cases and risks
- Edycja rekordu w trakcie push → `markSynced(key, updatedAt)` czyści `pending` tylko wtedy, gdy lokalny `updated_at` się nie zmienił, więc nowsza zmiana idzie w kolejnym push. (Q3)
- Zły zegar telefonu (czas z przyszłości) → serwer przycina do „teraz” i zwraca przyciętą wersję w `server_versions`, a telefon nadpisuje lokalny wiersz (`pending=0`). (Q20)
- Remis `updated_at` (zwykle ponowienie tego samego push po zerwanym połączeniu) → serwer bez zmian, `server_seq` się nie podbija, inne urządzenia nie pobierają duplikatu. (Q27)
- Wpis usunięty na A, później edytowany offline na B → `Resolve` porównuje tylko `updated_at`, więc późniejsza edycja z `deleted_at=null` przywraca wpis. (analysis.md: Q13)
- Ten sam produkt w ulubionych dodany na A i B → jeden wiersz na `(user_id, product_key)`, wygrywa późniejsza akcja. (Q8)
- Recents na kilku urządzeniach → serwer po każdym push przycina do 20, telefon po pull przycina do 20 tak samo. Lista jest deterministyczna bez tombstone'ów. (Q7)
- Pull przynosi rekord lokalnie `pending` → jest pomijany, serwer rozstrzyga przy następnym push. (Q25)
- Własny produkt z tym samym barcode utworzony offline na A i B → drugi push dostaje `DUPLICATE_BARCODE`. Bez wersji serwera dla tego id telefon robi lokalny tombstone, wpisy zostają (snapshot BR-007), a wskaźnik pokazuje błąd. (Q22, analysis.md: Q18)
- Own product usunięty na A, użyty offline na B w ulubionych/ostatnich → filtr przy odczycie ukrywa `own:{id}` z lokalnym tombstonem. Cudze udostępnione produkty (bez lokalnego wiersza) zostają widoczne. (Q21, Q22)
- Push z id należącym do innego usera albo z id wiersza OFF → `FORBIDDEN` bez `server_versions`, nic nie wycieka. `user_id` jest zawsze z JWT. Body powyżej 1 MB albo ponad 500 rekordów → 400. (Q26)
- Współbieżne push jednego usera z dwóch urządzeń → `pg_advisory_xact_lock` je serializuje, więc `server_seq` rośnie w kolejności commitów i pull niczego nie gubi. (Q2)
- Aplikacja zabita w trakcie cyklu → `pending` zostaje, a kursor zapisuje się w tej samej transakcji Drift co rekordy strony, więc ponowienie jest idempotentne. (Q14, Q25)
- „Synchronizuj teraz” podczas trwającego cyklu → dołącza do niego (single-flight). (Q11)
- Pierwszy pull po zalogowaniu się nie udał → `GoalsStatus.unavailable`, `StartScreen` z ponowieniem. (Q23)
- Sesja wygasła (401) → cykl staje bez retry, dane zostają. Po zalogowaniu tym samym kontem pending idą na serwer. Inne konto nie widzi ani nie wysyła cudzych wierszy (per `user_id`). (Q24)
- Dzień lub tydzień starszy niż `historyFrom` otwierany offline → komunikat bez częściowych sum, nawet jeśli pull przyniósł już pojedyncze zmienione wpisy tego dnia. O dostępności decyduje `isDayLocal`, nie obecność wierszy. (Q12)
- Pierwszy push po aktualizacji z pełną historią → telefon dzieli go na paczki po 500. Przy NFR-007 to kilka requestów. (Q13, Q17)
- Remis z różną treścią rekordu na dwóch urządzeniach w tej samej mikrosekundzie zostawia telefon z własną wersją (`markSynced`). Praktycznie niemożliwe przy znacznikach µs. (Q27)
- **[risk]** Ścieżka zapisu modułu bez `pending=1` cicho nie synchronizuje. Mitygacja: `pending` ustawiany w jednym miejscu każdego repozytorium (save/saveAll/toggle/record/saveOwn/goals save). (Q28)
- **[risk]** Błąd migracji Drift v3 na prawdziwych telefonach oznacza utratę danych. Mitygacja: dump schematu v2 przed zmianą, dump v3. (Q28)
- **[risk]** Duży zakres zmian: usunięcie `/v1/settings` i CRUD `/v1/products` dotyka kodu i kodu M2/M4. Mitygacja: brak hostowanych klientów (D-61), kontrakt najpierw, `make check-contract`. (Q28)
- **[risk]** Backfill historii działa tylko przy otwartej aplikacji, a starsze dni offline na nowym telefonie mogą być chwilowo niedostępne. Akceptowane (NFR-007), wznawiane od `historyFrom`. (Q28)
- **[risk]** Przegrana zmiana w konflikcie znika bez informacji, a „Wyloguj mimo to” kasuje niewysłane zmiany. Akceptowane biznesowo. (analysis.md: Q21)

## Done when
- `make check-contract`, `make lint` i `make test` są zielone. `make test-go` z `TEST_DATABASE_URL` po `make db-reset` (z `0007_sync.sql`) jest zielony.
- Kontrakt nie ma `/v1/settings` ani CRUD `/v1/products`, ma `/v1/sync/push`, `/v1/sync/pull` i `/v1/sync/entries`. Mobile i API korzystają tylko z nich do zapisu danych użytkownika.
- Zmiana wpisu, own product, ulubionego, ostatniego albo celów offline jest oznaczona `pending`, trafia na serwer po powrocie sieci i pojawia się na drugim urządzeniu po starcie, resume albo „Synchronizuj teraz”.
- Nowe urządzenie po zalogowaniu ma od razu 7 dni i cele, a starsza historia dociąga się w tle. Starszy dzień lub tydzień offline pokazuje komunikat bez częściowych sum.
- Ręczne wylogowanie robi sync, przy niewysłanych zmianach pokazuje dialog, a potem kasuje lokalne dane usera.
- Badge na zakładce Ustawienia i sekcja sync w Ustawieniach pokazują pending, błąd i ostatnią synchronizację.
- `architecture.md` (AD16) i `prd.md` (D-77, §13) są zaktualizowane.
