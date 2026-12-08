# M4 - produkty, skan, wyszukiwanie
issue: #9 https://github.com/makuchpatryk/lean-tracker/issues/9

## Goal
Dostarczyć moduł `products` w API i w mobile: skan kodu kreskowego, wyszukiwanie po nazwie i własne produkty (prywatne lub udostępnione). Do tego baza produktów z Open Food Facts (OFF) w naszym Postgresie, synchronizowana ręcznie komendą Go, z raportem braków i poprawkami autora przez CLI. Moduł zastępuje debugowe `ProductSource` z M3.

## Approach
- **[decision]** Jedna tabela `products`: wiersze OFF mają `owner_id NULL`, kolumna `source` (`off`/`own`), `manual_fields jsonb` z nazwami pól poprawionych przez autora. Check spójności: `source='own'` <=> `owner_id is not null`. Rejected: osobna tabela `off_products`, sztuczny użytkownik systemowy. (Q2)
- **[decision]** Zmiana schematu to nowa migracja `0006` z ALTER; `0002` bez zmian (forward-only). (Q10)
- **[decision]** Indeksy w `0006`: GIN `pg_trgm` (`gin_trgm_ops`) na `name` dla żywych wierszy (obsługuje `ILIKE`, bez `lower()`); częściowy unikat `(barcode) where source='off' and deleted_at is null`. Kod przechowywany bez normalizacji. (Q3, Q17, Q18)
- **[decision]** Sync OFF to komenda Go `apps/api/cmd/offsync`: strumieniowy odczyt zrzutu JSONL OFF (nie API OFF), batch `INSERT ... ON CONFLICT` przez pgx w transakcjach po N rekordów. Rejected: COPY do staging, paginowane API OFF, COPY partii do tabeli tymczasowej. (Q1, Q25)
- **[decision]** Upsert nadpisuje tylko pola spoza `manual_fields` (ochrona per pole). (Q6; analiza [risk] ponowny sync)
- **[decision]** Po awarii sync startuje od zera; upsert jest idempotentny, bez tabeli checkpointów. (Q7)
- **[decision]** Sync, `--report` i tryb poprawek biorą ten sam `pg_try_advisory_lock`; drugi bieg kończy się od razu z komunikatem. (Q12)
- **[decision]** Produkt, który zniknął z OFF albo stracił kcal, dostaje `deleted_at` (soft delete) i znika ze skanu oraz wyszukiwania. (Q5)
- **[decision]** Produkt OFF bez kcal (albo bez nazwy) trafia do raportu braków i jest niewidoczny dla użytkowników, dopóki autor nie uzupełni kcal. (analiza [scope]; FR-007)
- **[decision]** Mini aplikacja z analizy to CLI w `cmd/offsync`: `--report` zapisuje lokalnie CSV braków, tryb `--fix <barcode> --<pole> <wartość>` zapisuje wartość i dopisuje pole do `manual_fields`. Bez ekranu w mobile. Rejected: ekran ukryty za id autora. (Q13, Q14, Q15)
- **[decision]** API: `GET /v1/products/search?q=` (min. 2 znaki, max. 30) jako jedno zapytanie SQL z `CASE` po źródle (własne, udostępnione, OFF) i `LIMIT 30`. Ulubione i ostatnie sortuje klient z Drift. Rejected: dwa zapytania scalane w Go. (Q9)
- **[decision]** Wyszukiwanie ma `statement_timeout` (`SET LOCAL` w transakcji zapytania), bo dla 2 znaków indeks trigram nie działa i `ILIKE '%ab%'` skanuje miliony wierszy. Po przekroczeniu limitu odpowiedź to pusta lista, a zdarzenie trafia do logu. (Q26)
- **[decision]** Skan to jedno `GET /v1/products/barcode/{code}`. Zwraca listę kandydatów w kolejności: własny produkt użytkownika, udostępnione, OFF. Dwa udostępnione produkty z tym samym kodem wracają oba. (Q16; analiza Edge cases)
- **[decision]** CRUD własnych produktów: `POST /v1/products`, `PUT /v1/products/{id}`, `DELETE /v1/products/{id}` (soft delete). Edytuje i usuwa tylko autor produktu, `is_shared` domyślnie `false`. (FR-008, BR-009)
- **[decision]** Filtr widoczności w każdym zapytaniu: `deleted_at is null and (owner_id = $user or (source='own' and is_shared) or source='off')`. (BR-001, BR-009; Q21)
- **[decision]** Drift v2: lokalnie przechowywane są własne produkty, ulubione i ostatnie. Pełna baza OFF nie trafia na urządzenie. (Q4, Q24)
- **[decision]** Skaner: `mobile_scanner` (EAN-13, EAN-8, UPC-A, UPC-E), użyty tylko w `infrastructure`. (Q22)
- **[decision]** Klucz produktu OFF w ulubionych i ostatnich to `off:{barcode}`, a własnego `own:{product_id}` (PRD §13). Ulubione i ostatnie trzymają snapshot, więc soft delete produktu ich nie psuje. (Q5)
- **[fit]** Moduł API `internal/products/products.go` z `New(db, clock)` i warstwami `internal/{domain,application,infrastructure,transport}`, jak `settings` (AD11). SQL tylko w repozytorium, typowane błędy mapowane w `transport` (AD5). Logika importu to use case `SyncOFF` w module, a `cmd/offsync` tylko składa zależności. (Q1, Q8)
- **[fit]** Moduł mobile `lib/products/` z warstwami, własne tabele Drift w `infrastructure/` (AD12), publiczne wejście `lib/products/products.dart`. Diary deklaruje własny port i typ (AD3), a `app/providers.dart` podłącza adapter (AD9). (Q4)
- **[fit]** Kolejność: kontrakt (`make sync-contract`, `make check-contract`, `make gen`), potem API, na końcu mobile. (Q11)
- **[fit]** Limity produktu (nazwa 1–120, marka ≤80, kod 8–13 cyfr, kcal 0–9999, makro 0–100, porcja 0.1–10000) w kontrakcie i w `kernel/limits` obu aplikacji, z testem zgodności (AD6). (FR-008)
- **[fit]** `offsync` czyta `DATABASE_URL` przez `internal/platform/config`, bez nowych sekretów. (Q21; NFR-004)
- **[deviation]** Test repozytorium `products` tworzy świeżą bazę przez `TEST_DATABASE_URL` i stosuje stub auth oraz migracje `0001–0006`. Bez zmiennej test jest pomijany. To odejście od wzorca `settings`, gdzie test korzysta z bazy po `make db-reset`. Powód: test sprawdza samą migrację i nie koliduje z bazą lokalną. (Q19, Q23)
- **[trade-off]** Własna baza zamiast OFF na żywo: stabilność i poprawki autora kosztem świeżości i pracy autora. Sync jest ręczny, bez harmonogramu. (analiza [trade-off])
- **[trade-off]** Import wszystkich produktów OFF z kcal mimo limitu 500 MB Supabase Free: konflikt z PRD D-3/D-4 przyjęty przez użytkownika, zapisany jako ryzyko i user action. (Q20)
- **[docs to update]** `.ai-flow/docs/prd.md`: §13 `products` (wiersze OFF po stronie serwera, `owner_id` nullable, `source`, `manual_fields`), D-49 (zastąpione), FR-005/FR-006/FR-007 i §15 Integrations (OFF przez własną bazę, bez `OFF_UNAVAILABLE` i timeoutu 5 s), §18 (`mobile_scanner`), nowa decyzja D-76. (analiza [scope])
- **[docs to update]** `.ai-flow/docs/architecture.md`: Directory layout (`cmd/offsync/`), Stack (`mobile_scanner`, `pg_trgm`), nowa decyzja AD13 (jedna tabela z `source` i `manual_fields`, `cmd/offsync` jako drugi punkt wejścia API). (Q1, Q2, Q3, Q22)
- **[docs to update]** `.ai-flow/docs/code-quality.md`: usunąć wpis "Known debt" o dev seed products. (analiza [scope])

## Steps
1. [x] Kontrakt `apps/api/openapi.yaml`: schematy `Product`, `ProductInput`, `ProductList` (lista dla search i barcode), trasy `GET /v1/products/search`, `GET /v1/products/barcode/{code}`, `POST /v1/products`, `PUT` i `DELETE /v1/products/{id}`, limity pól wg FR-008, nowe kody w `ErrorCode` (`PRODUCT_NOT_FOUND`, `DUPLICATE_BARCODE`, `FORBIDDEN` dla edycji cudzego produktu). Potem `make sync-contract`, `make check-contract`, `make gen`.
2. [x] `kernel/limits` (Go `internal/kernel/limits/limits.go`, Dart `lib/kernel/limits/limits.dart`): stałe limitów produktu; rozszerzyć testy zgodności z kontraktem w obu aplikacjach.
3. [x] Migracja `apps/api/db/migrations/0006_products_off.sql`: `create extension if not exists pg_trgm`; `owner_id` drop not null; `source text not null default 'own' check (source in ('off','own'))`; `manual_fields jsonb not null default '[]'`; check `(source = 'own') = (owner_id is not null)`; częściowy unikat OFF po `barcode`; GIN trigram na `name` where `deleted_at is null`. Sprawdzić `make db-reset`.
4. [x] API domain `internal/products/internal/domain/`: `Product`, `Source`, walidacja FR-008 z typowanymi błędami, mapowanie OFF->`Product` (FR-007: `ml` dla `ml`/`l`, brak makro = 0, brak nazwy lub kcal = brak), reguła merge per pole z `manual_fields`, kolejność kandydatów przy kodzie. Testy jednostkowe obok.
5. [x] API application `internal/products/internal/application/`: use case'y `Search`, `LookupBarcode`, `CreateOwn`, `UpdateOwn`, `DeleteOwn`, `SyncOFF` (porty: źródło rekordów OFF, repozytorium z upsertem, soft delete brakujących, lockiem), `GapsReport`, `FixField`. Testy z fake'ami: nadpisanie tylko pól spoza `manual_fields`, soft delete zniknięć, braki do raportu, ponowny bieg bez zmian.
6. [x] API infrastructure `internal/products/internal/infrastructure/repository.go`: pgx, jawne kolumny, parametry; search z `CASE`, `LIMIT 30`, `SET LOCAL statement_timeout` i pustą listą przy przekroczeniu; lookup po kodzie; CRUD z filtrem widoczności; batch `INSERT ... ON CONFLICT` z merge per pole; soft delete; advisory lock. Czytnik zrzutu JSONL OFF `infrastructure/off_dump.go` (strumieniowo).
7. [x] `infrastructure/repository_test.go`: świeża baza z `TEST_DATABASE_URL`, stub auth + `0001–0006`, skip bez zmiennej. Przypadki: wyszukiwanie trigram i kolejność `CASE`, własny przed udostępnionym, dwa udostępnione z tym samym kodem, cudzy prywatny niewidoczny, unikat OFF, upsert nie rusza `manual_fields`, soft delete, timeout zwraca pustą listę.
8. [x] API transport `internal/products/internal/transport/handler.go` + fasada `internal/products/products.go`: walidacja wejścia, mapowanie błędów na kody kontraktu. Dodać `*products.Handler` do `apiServer` w `cmd/api/server.go` i `products.New(pool, clock.System{})` w `cmd/api/main.go`. Test `transport/handler_test.go`.
9. [x] `apps/api/cmd/offsync/main.go`: tryby sync (ścieżka zrzutu), `--report` (CSV braków), `--fix <barcode> --<pole> <wartość>`; `DATABASE_URL` przez `config`; wszystkie tryby pod jednym advisory lockiem. Test parsowania flag i formatu CSV w `cmd/offsync/main_test.go`.
10. [x] Mobile Drift: tabele w `lib/products/infrastructure/` (własne produkty, ulubione, ostatnie z kluczem `off:{barcode}` / `own:{id}` i snapshotem), dopisane w `lib/app/database.dart`, `schemaVersion` 2 z `onUpgrade`; `make gen-dart`. Test migracji v1 -> v2 w `test/products/infrastructure/`.
11. [x] Mobile domain i application `lib/products/`: encja i walidacja (limity z `kernel/limits`); `SearchProducts` (min. 2 znaki; najpierw lokalne ulubione, ostatnie i własne, potem API; offline tylko lokalne); `LookupBarcode` (lokalnie, potem API; offline i brak lokalnie -> `OFFLINE_LOOKUP_UNAVAILABLE`); `CreateOwn`/`EditOwn`/`DeleteOwn`; `ProductFromEntry` (prywatny produkt z wartości wpisu). Testy z fake'ami w `test/products/`.
12. [x] Mobile infrastructure: repozytorium Drift, adapter API (`lib/gen/`), adapter skanera `mobile_scanner` (`pubspec.yaml`, uprawnienie kamery w `AndroidManifest.xml` i `Info.plist`).
13. [x] Mobile presentation `lib/products/presentation/`: ekran skanu (odmowa uprawnień -> komunikat z linkiem do ustawień), ekran dodawania z wyszukiwaniem, lista wyboru przy kilku kandydatach, wybór "dodaj własny produkt / wpisz bez produktu" przy braku wyniku lub brakach, formularz własnego produktu (kod z pre-fill, przełącznik udostępniania domyślnie wyłączony), "dodaj produkt" z wpisu bez produktu. Teksty w ARB (PL, EN), `Semantics`. Widget testy z tagiem `widget`.
14. [x] Atrybucja OFF (ODbL) w ekranie informacji, tekst w ARB.
15. [x] Wpięcie: `lib/products/products.dart`, overrides w `lib/app/providers.dart`, trasy w `lib/app/router.dart`; port produktów w `diary` przepięty na moduł (AD3); usunąć `lib/diary/infrastructure/dev_seed_products.dart`, `NoProducts` i eksport w `diary.dart`; dodać `lib/products` do `lint-dart` w `Makefile`.
16. [x] Docs: zaktualizować `prd.md`, `architecture.md` i `code-quality.md` zgodnie z punktami `[docs to update]`.

## Edge cases and risks
- Kod w prywatnym produkcie użytkownika i w udostępnionym cudzym -> pierwszy kandydat to własny. (analiza Edge cases; Q16)
- Dwa udostępnione produkty z tym samym kodem -> lista obu, użytkownik wybiera. (analiza Edge cases; Q16)
- Produkt nieznaleziony lub z brakami -> wybór: dodaj własny (kod z pre-fill, BR-008) albo wpisz bez produktu. (analiza Edge cases)
- Wpis bez produktu, potem "dodaj produkt" -> prywatny własny produkt z wartości wpisu; wpis bez zmian (BR-007). (analiza Edge cases)
- Produkt OFF bez kcal -> raport braków, niewidoczny; po `--fix` kcal widoczny, a pole jest chronione przed kolejnym syncem. (Q6, Q13, Q14)
- Ponowny sync z ręczną poprawką -> pola z `manual_fields` pominięte, reszta aktualizowana. (Q6)
- Sync przerwany -> ponowny bieg od zera, idempotentny upsert. (Q7)
- Dwa biegi `offsync` naraz albo `--fix` w trakcie syncu -> advisory lock, drugi kończy się od razu. (Q12)
- Produkt zniknął z OFF -> soft delete; ulubione i ostatnie zachowują snapshot. (Q5)
- Wyszukiwanie 2-znakowe na dużej bazie -> `statement_timeout`, pusta lista. (Q26)
- Brak sieci i kod nie lokalnie -> `OFFLINE_LOOKUP_UNAVAILABLE` z opcją wyszukiwania lokalnego lub własnego produktu. (BR-014, FR-005)
- `is_shared` zmienione na `false` -> znika z cudzych wyników; cudze wpisy bez zmian. (BR-009, BR-007)
- Istniejące wiersze `products` z `0002` -> `source` z domyślną wartością `'own'`, `owner_id` dalej ustawiony. (Q10)
- **[risk]** Pełny import OFF z indeksem trigram przekroczy 500 MB Supabase Free (baza przechodzi w tryb tylko do odczytu) - zmierzyć rozmiar lokalnie po pełnym syncu; przed syncem na hostowanej bazie decyzja o planie (user action). (Q20)
- **[risk]** API łączy się rolą `postgres` (D-62), więc izolacja zależy tylko od filtrów SQL - filtr widoczności w każdym zapytaniu i test repozytorium na cudzy prywatny produkt. (BR-001, Q21)
- **[risk]** Skan p95 > 4 s (NFR-001) - jedno zapytanie po unikatowym indeksie; pomiar na urządzeniu. (Q16, Q17)
- **[risk]** Błędne dane OFF, brak moderacji udostępnionych, zaniedbany sync - poprawki autora przez CLI; akceptowane przy tej skali. (analiza [risk])
- **[risk]** Naruszenie ODbL - atrybucja w ekranie informacji. (analiza [risk])

## Tests
- Domena produktu, mapowanie OFF, merge `manual_fields`, kolejność kandydatów w `apps/api/internal/products/internal/domain/*_test.go` - krok 4 (Q6, Q8)
- Use case'y z fake'ami, w tym `SyncOFF` i `FixField`, w `apps/api/internal/products/internal/application/*_test.go` - krok 5 (Q5, Q7, Q8)
- Repozytorium na świeżej bazie z migracjami w `apps/api/internal/products/internal/infrastructure/repository_test.go` - kroki 3, 6, 7 (Q19, Q23)
- Handler w `apps/api/internal/products/internal/transport/handler_test.go` - krok 8
- Flagi i CSV w `apps/api/cmd/offsync/main_test.go` - krok 9 (Q13)
- Zgodność limitów z kontraktem w `internal/kernel/limits/limits_contract_test.go` i `apps/mobile/test/kernel/limits_contract_test.go` - krok 2 (AD6)
- Migracja Drift v1 -> v2 w `apps/mobile/test/products/infrastructure/` - krok 10 (code-quality: zmiana logiki z testem)
- Use case'y mobile (wyszukiwanie online i offline, lookup, `ProductFromEntry`) w `apps/mobile/test/products/` - krok 11 (Q4)
- Widget testy ekranów (tag `widget`) w `apps/mobile/test/products/presentation/` - krok 13
- For the `test` stage: pomiar NFR-001 na fizycznym urządzeniu, pełny import OFF lokalnie (czas, rozmiar bazy i indeksu, `EXPLAIN` wyszukiwania), kryteria FR-005–FR-008 na urządzeniu.

## Done when
- `make lint`, `make test`, `make check-contract` zielone; `make db-reset` stosuje `0006`.
- Kryteria akceptacji FR-005–FR-008 spełnione na fizycznym urządzeniu; NFR-001 zmierzone. (PRD M4)
- `offsync` importuje zrzut OFF lokalnie, `--report` daje CSV braków, `--fix` uzupełnia pole, a ponowny sync go nie nadpisuje. (Q1, Q6, Q13, Q14)
- Dev seed usunięty, atrybucja OFF w ekranie informacji, docs zaktualizowane.
- User action: przed pierwszym `offsync` na hostowanym Supabase (od M8, D-61) sprawdzić rozmiar bazy po lokalnym pełnym imporcie względem 500 MB i zdecydować o planie albo budżecie. (Q20)
- User action: pobrać zrzut OFF (JSONL) i uruchomić `offsync` ręcznie z `DATABASE_URL` w środowisku. (Q1, Q21)
