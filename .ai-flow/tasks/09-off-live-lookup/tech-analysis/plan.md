# OFF live lookup

## Goal
API przestaje trzymać produkty Open Food Facts w Postgresie: szukanie po nazwie i skan pobierają OFF na żywo przez nasze API (proxy z cache w pamięci i hamulcem), a telefon zapisuje wszystkie produkty OFF z odpowiedzi do lokalnego cache (limit 10000), z którego korzysta offline i gdy OFF nie odpowiada. Import `offsync` i wiersze `source = off` na serwerze znikają.

## Approach
- **[decision]** API jest proxy do OFF: moduł `products` w Go woła OFF i scala wynik z own/shared z bazy; telefon nie zna OFF. Rejected: telefon woła OFF bezpośrednio (limity per IP użytkownika, ale zmiana privacy policy i AD13). (Q1)
- **[decision]** Szukanie po nazwie: Search-a-licious (`search.openfoodfacts.org/search`); kod: `world.openfoodfacts.org/api/v2/product/{code}` z `fields=`. Rejected: `/cgi/search.pl` (wolny, 10 req/min). (Q2)
- **[decision]** Kontrakt: `ProductList.off_unavailable: boolean` (required) dla `/v1/products/search` i `/v1/products/barcode/{code}`; przy błędzie/timeoucie/hamulcu OFF API zwraca 200 z own/shared i `off_unavailable = true`. Rejected: 503. (Q3)
- **[decision]** Telefon: nowy port `OffProductCache` w `products/application`; `SearchProducts`, `LookupBarcode` i `RecordRecent` zapisują i czytają cache, adapter Drift w `infrastructure`. Rejected: dekorator na `ProductsApi`. (Q4)
- **[decision]** Skan online: najpierw API (świeży OFF + own/shared), lokalne own (także niezsynchronizowane) i cache tylko jako uzupełnienie/fallback; offline lub błąd API: lokalne + cache. (Q5)
- **[decision]** Ten sam klucz `off:{barcode}` lokalnie (ulubione/ostatnie) i z API/cache: pozycja z listy lokalnej, wartości ze świeższego źródła (API online, cache offline). Snapshoty ulubionych/ostatnich w bazie bez zmian. (Q6)
- **[decision]** Cache telefonu: tabela Drift `off_products` (schemat v6), klucz `(user_id, barcode)`, limit 10000; po przekroczeniu usuwane wiersze z najstarszym `used_at`, z wyjątkiem `logged = true` i kodów w żywych ulubionych/ostatnich. (Q7, Q13 biz)
- **[decision]** Szukanie w cache: kolumna `search_name` = `name.toLowerCase()` + ` ` + `brand.toLowerCase()` zapisana w Dart; zapytanie `search_name LIKE '%q%' ESCAPE '\'` z escapowaniem `%`, `_`, `\`, limit 30. Rejected: FTS5. (Q8)
- **[decision]** Cache per użytkownik (`user_id`, BR-001), czyszczony przy wylogowaniu z czyszczeniem i usunięciu konta. (Q9)
- **[decision]** Ograniczenie ruchu do OFF: cache w pamięci API (szukanie TTL 1 h, kod TTL 24 h, LRU 2000 wpisów, tylko udane odpowiedzi OFF, także puste); OFF pytany tylko dla zapytań ≥ 3 znaków (2 znaki: own/shared, `off_unavailable = false`); pauza wpisywania w telefonie bez zmian (300 ms). (Q10, Q11)
- **[decision]** Hamulec w API: najwyżej 8 wyszukiwań/min i 80 zapytań o kod/min do OFF (okno minutowe, liczone tylko prawdziwe wywołania, nie trafienia w cache); po HTTP 429 od OFF przerwa 5 min. Przekroczenie = `off_unavailable = true` bez wołania OFF. Wartości jako stałe adaptera. (Q12, Q17)
- **[decision]** Nagłówek `User-Agent: LeanTracker/1.0 (<OFF_CONTACT>)`; `OFF_CONTACT` opcjonalna zmienna środowiskowa API (pusta: bez nawiasu). (Q13)
- **[decision]** Timeout każdego wywołania OFF: 3 s (context). (Q14)
- **[decision]** Migracja `0009`: `delete from public.products where source = 'off'` + `drop index if exists products_off_barcode_live_key`; kolumny `source`, `manual_fields` i ograniczenia zostają (stare API działa dalej). (Q15)
- **[decision]** Ochrona produktów z wpisów: `RecordRecent` (wołany po zapisie wpisu przez `EntryUsageRecorder`, AD14) robi upsert produktu OFF do cache z `logged = true`. Wpisy z innego telefonu nie chronią. Rejected: port do diary przez `app/`. (Q16)
- **[decision]** Kolejność OFF w szukaniu: bez filtra kraju, produkty z `countries_tags` zawierającym `en:poland` przed pozostałymi (sortowanie stabilne w domenie Go, kolejność trafności OFF w grupie). Kod zawsze globalnie. (Q18)
- **[decision]** Jeden provider `clearLocalUserDataProvider` w `app/` (wipe sync + przypomnienia + cache OFF) zastępuje trzy powtórzone sekwencje (`account_gone.dart`, `router.dart`, `LocalUserWipe`). (Q19)
- **[decision]** `deploy-api.yml`: `--max-instances 1`, żeby hamulec i cache API były globalne. (Q20)
- **[fit]** Adapter OFF i cache TTL w `products/internal/infrastructure`, port `OFFCatalog` w `products/internal/application`, mapowanie i kolejność w `domain` (reuse `MapOFF`, `OFFID`, `Fields.Missing`, `InCountry`); `products.New` buduje adaptery z handle'i od `cmd/api` (AD11). Wyniki OFF bez nazwy lub kcal odrzucane jak dziś (FR-007, analysis Q7). (Q1, Q2)
- **[fit]** Mobile: port deklarowany w `application`, adapter Drift jako tabela modułu `products` (AD12), provider jako override point (AD9), błędy jako wartości (AD5). Cache nie jest `SyncSource` (analysis Q6, AD4). (Q4, Q9)
- **[fit]** Kontrakt najpierw: `apps/api/openapi.yaml` → `make sync-contract`, `make gen`. (Q3)
- **[docs to update]** `architecture.md`: AD13 (nowa treść: OFF na żywo przez API, cache telefonu, brak importu), AD18 (zdanie o `--country`), Directory layout (`cmd/offsync`), Stack (Hosting: max 1 instancja). (Q1, Q20)
- **[docs to update]** `deploy.md`: usunąć sekcję „Open Food Facts import”, dodać `OFF_CONTACT` do zmiennych, `--max-instances 1`, krok `VACUUM FULL` po migracji 0009; „What Claude may run” bez `offsync`. (Q13, Q15, Q20)
- **[docs to update]** `app-flow.md` (diagram Postgres, tabela usług „Open Food Facts dump”, flow szukania i skanu, offline), `prd.md` (FR-005, FR-006, FR-007, sekcja źródeł danych, model danych `products.source`, M4 includes, nowa decyzja zastępująca D-76), `privacy-policy.md` PL i EN (API przesyła do OFF wpisane frazy i kody, bez danych użytkownika), `local-android-testing.md` (wzmianki o `offsync`). (Q1, Q10)

## Steps
1. [x] Kontrakt `apps/api/openapi.yaml`: `ProductList` dostaje `off_unavailable: { type: boolean }` w `required`; opisy `/v1/products/search` i `/barcode/{code}` mówią o OFF na żywo, 3 znakach i fladze. `make sync-contract`, `make gen` (Go `internal/gen/openapi`, Dart `lib/gen/`).
2. [x] Migracja `apps/api/db/migrations/0009_off_live_lookup.sql`: `delete from public.products where source = 'off';` i `drop index if exists public.products_off_barcode_live_key;` z komentarzem (AD13, kolumny zostają dla starego API).
3. [x] Go domain `internal/products/internal/domain/off.go`: zostają `OFFRecord`, `MapOFF`, `OFFID`, `InCountry`; nowa `OrderOFF(records/products)` - stabilnie najpierw `en:poland`; usunąć `MergeOFF`, `CountryTag`; `fix.go` (`ApplyFix`) i jego testy usunąć; komentarze o offsync w `product.go` poprawić. Testy w `off_test.go`: Polska przed resztą, kolejność w grupie zachowana, niekompletne odrzucane.
4. [x] Go application `ports.go`: nowy port `OFFCatalog` (`Search(ctx, query) ([]domain.Product, error)`, `ByBarcode(ctx, code) (*domain.Product, error)`) i błąd `ErrOFFUnavailable`; usunąć `OFFSource`, `SyncStore`, `Locker`, `ErrLocked`, `ErrEmptyDump`. `Repository.Search`/`ByBarcode` czytają tylko `source = 'own'`.
5. [x] Go application `search.go`: `Search.Execute` zwraca `(products, offUnavailable, error)`: DB own/shared i (dla ≥ 3 znaków) OFF równolegle; wynik own, shared, potem OFF (`OrderOFF`) do 30; błąd OFF → `offUnavailable = true`, błąd bazy → błąd. `LookupBarcode.Execute` analogicznie: own/shared z bazy + OFF z `ByBarcode`, `OrderCandidates`. Usunąć `sync_off.go`, `gaps_fix.go` i ich testy. Testy w `products_test.go` z fake `OFFCatalog`: kolejność, limit 30, 2 znaki bez OFF, błąd OFF = flaga, błąd DB = błąd.
6. [x] Go infrastructure `off_client.go`: klient HTTP (`*http.Client` z zewnątrz), timeout 3 s przez context, `User-Agent: LeanTracker/1.0 (<contact>)`, Search-a-licious z `q`, `page_size=30`, `fields` (code, product_name, brands, product_quantity_unit, nutriments, serving_quantity, countries_tags), produkt po kodzie z `fields=`; mapowanie przez `MapOFF`, odrzucenie niekompletnych; status 404/`status: 0` = brak produktu; 429 → osobny błąd dla hamulca; ciało zamykane, nic z zapytania nie logowane. Testy `off_client_test.go` na `httptest.Server` z nagranymi JSON (szukanie, produkt, brak, 429, timeout, zły JSON).
7. [x] Go infrastructure `off_guard.go`: dekorator `OFFCatalog` z cache LRU w pamięci (2000 wpisów, szukanie po znormalizowanej frazie TTL 1 h, kod TTL 24 h, tylko udane odpowiedzi) i hamulcem (8 szukań/min, 80 kodów/min, 5 min przerwy po 429; przekroczenie = `ErrOFFUnavailable` bez wywołania), bezpieczny dla wielu goroutine, zegar `clock.Clock`. Testy `off_guard_test.go` z fake zegarem i fake katalogiem: trafienie w cache, wygaśnięcie TTL, LRU, limit na minutę, przerwa po 429, błąd nie trafia do cache.
8. [x] Go infrastructure: z `repository.go` usunąć `OFFByBarcodes`, `SaveOFF`, `HideUnseenOFF`, `EachIncompleteOFF` i część OFF z `byBarcodeSQL`/`searchSQL`/`visible`; usunąć `off_dump.go`, `locker.go` i ich testy; `repository_test.go` i `migration_0007_test.go` dostosować (bez wierszy OFF).
9. [x] Go transport `handler.go`: mapuje `offUnavailable` na `OffUnavailable` w obu odpowiedziach; testy w `handler_test.go`.
10. [x] Go facade `products.go`: `New(db DB, httpClient *http.Client, clk clock.Clock, offContact string)` buduje klienta OFF i `off_guard`; usunąć `offsync.go`. `cmd/api/main.go` tworzy `http.Client`, czyta `OFF_CONTACT` przez `platform/config` (`Config.OFFContact`, opcjonalne) i przekazuje. Usunąć `apps/api/cmd/offsync/`, `config.LoadDatabaseURL` (jeśli bez innego wywołania) i wzmiankę o offsync w `sync/internal/infrastructure/unit_of_work.go`.
11. [x] `.github/workflows/deploy-api.yml`: `--max-instances 1` i przekazanie `OFF_CONTACT` z `vars.OFF_CONTACT` do env-file, gdy ustawione.
12. [x] Mobile Drift `lib/products/infrastructure/off_products_table.dart`: tabela `off_products` (`user_id`, `barcode`, `id`, `name`, `brand`, `base_unit`, `kcal_per_100`, `protein_per_100`, `fat_per_100`, `carbs_per_100`, `serving_size`, `search_name`, `used_at`, `logged` default false; PK `(user_id, barcode)`; indeks `(user_id, used_at)`); eksport w `products.dart`; `app/database.dart` dodaje tabelę, `schemaVersion` 6, `if (from < 6) await m.createTable(offProducts)`; `build_runner` generuje `*.drift.dart`.
13. [x] Mobile port `lib/products/application/product_ports.dart`: `OffProductCache` (`saveAll(List<Product>, {now})`, `markLogged(Product, {now})`, `search(String query)`, `byBarcode(String code)`, `clear()`); `ProductsApi` zwraca `RemoteResult<RemoteProducts>` (`items`, `offUnavailable`).
14. [x] Mobile adapter `lib/products/infrastructure/drift_off_product_cache.dart`: upsert w jednej transakcji z `used_at = now` i `search_name`; po zapisie usunięcie nadmiaru ponad 10000 najstarszych wg `used_at` z pominięciem `logged` i kodów z żywych `favorites`/`recents` tego usera (`off:` + barcode); `markLogged` = upsert z `logged = true`; `search` przez `LIKE` z escapowaniem, limit 30, po `used_at desc`; błędy Drift jako wartości/pusta lista (AD5). Testy `test/products/infrastructure/drift_off_product_cache_test.dart` (in-memory DB): polskie litery, escapowanie, limit i kolejność usuwania, ochrona logged/ulubionych/ostatnich, izolacja userów, `clear`.
15. [x] Mobile `api_products.dart`: mapowanie `offUnavailable` z odpowiedzi do `RemoteProducts`.
16. [x] Mobile `search_products.dart`: online OK → zapis OFF z API do cache; lista = lokalne (ulubione, ostatnie, własne) z podmianą wartości `off:` na świeże z API, potem nowe z API; `offUnavailable` → dołożyć wyniki z cache (bez duplikatów) i flaga `offResultsMissing`; offline/błąd → lokalne + cache, podmiana wartości `off:` z cache, `onlineResultsMissing`. Testy w `test/products/application/search_products_test.dart` z fake'ami.
17. [x] Mobile `lookup_barcode.dart`: online OK → lokalne own z kodem + wyniki API bez duplikatów, wartości `off:` z API, zapis OFF do cache; puste i bez flagi → `BarcodeNotFound`; puste z `offUnavailable` → lokalne + cache, puste → `OfflineLookupUnavailable`; offline/błąd → lokalne `byBarcode` + cache, puste → `OfflineLookupUnavailable`. Testy `lookup_barcode_test.dart`.
18. [x] Mobile `record_recent.dart`: dla produktu OFF dodatkowo `cache.markLogged` (wynik ignorowany, best effort jak AD14); test w `record_recent_test.dart`.
19. [x] Mobile presentation: `product_providers.dart` - `offProductCacheProvider` (override point) wpięty do `SearchProducts`, `LookupBarcode`, `RecordRecent`; `add_product_screen.dart` pokazuje nowy komunikat dla `offResultsMissing`; ARB `productsOffUnavailable` w `app_pl.arb` i `app_en.arb` („Wyniki z Open Food Facts są chwilowo niedostępne.”), `flutter gen-l10n` (wygenerowane pliki commitowane); scan screen bez zmian ekranu.
20. [x] Mobile `app/`: `providers.dart` override `offProductCacheProvider` → `DriftOffProductCache(db, userId)` i wersja wylogowana (pusta); `clearLocalUserDataProvider` (wipe sync, przypomnienia, `cache.clear()`); `account_gone.dart`, `router.dart` i `LocalUserWipe` w `account_adapters.dart` wołają go zamiast własnych sekwencji.
21. [x] Komentarze i dokumentacja kodu: `Product`/`ProductSource` w `product.dart` (OFF nie z importu), komentarz `ProductsApi`, opis pakietu `products.go`.
22. [x] Docs: `architecture.md`, `deploy.md`, `app-flow.md`, `prd.md`, `privacy-policy.md`, `local-android-testing.md` wg pozycji `[docs to update]`.

## Edge cases and risks
- OFF zwraca błąd, timeout 3 s lub hamulec odmawia → API: own/shared + `off_unavailable = true`; telefon: lokalne + cache z komunikatem `productsOffUnavailable`. (Q3, Q12, Q14)
- Brak sieci przy szukaniu → lokalne + cache, komunikat offline jak dziś. (Q5, analysis Q14)
- Skan bez sieci, kod w cache → `BarcodeFound` z cache; spoza cache → `OfflineLookupUnavailable`. (Q5)
- Skan online, własny produkt jeszcze niezsynchronizowany → dokładany z lokalnych own przed wynikami API. (Q5)
- Zapytanie 2-znakowe → bez OFF, `off_unavailable = false`, bez komunikatu. (Q11)
- Produkt OFF bez nazwy lub kcal albo z wartościami poza limitami → odrzucony w API (`MapOFF`, `Missing`); przy skanie `BarcodeNotFound` → formularz własnego produktu. (analysis Q7)
- Ten sam produkt w ulubionych/ostatnich i w świeżej odpowiedzi → pozycja z listy lokalnej, wartości świeże; snapshoty w bazie bez zmian. (Q6)
- Wpis dziennika zachowuje snapshot; `source_ref` = kod, klucze `off:{barcode}` bez zmian, więc sync ulubionych/ostatnich/wpisów działa bez wierszy OFF na serwerze. (analysis Q5)
- Cache pełny (10000) → usuwane najstarsze `used_at` bez `logged` i bez żywych ulubionych/ostatnich; zapis i usuwanie w jednej transakcji, więc równoległe szukania nie zostawią połowicznego stanu. (Q7, Q16)
- Fraza z `%`, `_`, `\` w szukaniu offline → escapowana, bez dzikich dopasowań. (Q8)
- Wylogowanie z czyszczeniem / usunięcie konta / `ACCOUNT_DELETED` → cache usera usunięty razem z resztą. (Q9, Q19)
- Stare API po migracji 0009 (okno między migracją a nowym obrazem) → szukanie i skan bez OFF przez kilka minut; stary telefon z nowym API ignoruje nieznane pole `off_unavailable` i działa jak dziś, tylko bez cache. (Q15)
- **[risk]** Limity OFF przy ruchu z jednego IP Cloud Run - hamulec 8/80 na minutę, cache 1 h / 24 h, max 1 instancja; przy większym ruchu częściej `off_unavailable`. Obserwujemy (analysis Q9). (Q10, Q12, Q17, Q20)
- **[risk]** Jedna instancja Cloud Run ogranicza przepustowość API - przy obecnej skali wystarcza; zmiana wymaga wspólnego hamulca (np. w bazie) w osobnym zadaniu. (Q20)
- **[risk]** Search-a-licious to nowszy serwis OFF; format odpowiedzi (`hits`, `nutriments`, sortowanie) może się różnić od założeń - implement nagrywa prawdziwą odpowiedź jako fixture testu i zatrzymuje się z pytaniem, jeśli brakuje wartości odżywczych. (Q2)
- **[risk]** Trafność wyszukiwania inna niż trigram w naszej bazie (inne wyniki dla tej samej frazy) - akceptowane z wyborem źródła; Polska wyżej łagodzi szum. (Q2, Q18)
- **[risk]** `DELETE` nie zmniejsza pliku tabeli w Postgresie; miejsce wraca do limitu 500 MB dopiero po `VACUUM FULL` - user action po migracji. (Q15)

## Tests
- Domena Go: `OrderOFF`, mapowanie niekompletnych w `internal/products/internal/domain/off_test.go` - krok 3 (Q18)
- Use case'y Go z fake `OFFCatalog` w `internal/products/internal/application/products_test.go` - krok 5 (Q3, Q11)
- Klient OFF na `httptest.Server` z nagranymi JSON w `internal/products/internal/infrastructure/off_client_test.go` - krok 6 (Q2, Q13, Q14)
- Cache TTL, LRU i hamulec z fake zegarem w `off_guard_test.go` - krok 7 (Q11, Q12, Q17)
- Repozytorium bez OFF (`make test-go-db`) w `repository_test.go`, `migration_0007_test.go` - krok 8 (Q15)
- Handler: mapowanie flagi w `internal/products/internal/transport/handler_test.go` - krok 9 (Q3)
- Kontrakt: `make check-contract`, `limits_contract_test.go` bez zmian - krok 1 (Q3)
- Adapter Drift cache (in-memory) w `apps/mobile/test/products/infrastructure/drift_off_product_cache_test.dart` - krok 14 (Q7, Q8, Q9, Q16)
- Use case'y Dart z fake'ami w `apps/mobile/test/products/application/` (`search_products_test.dart`, `lookup_barcode_test.dart`, `record_recent_test.dart`) - kroki 16-18 (Q5, Q6, Q16)
- Testy offsync (`cmd/offsync/main_test.go`, `sync_off_test.go`, `gaps_fix_test.go`, `off_dump_test.go`, `fix` w `product_test.go`) usunięte razem z kodem - kroki 3, 5, 8, 10 (analysis Q10)
- For the `test` stage: `make lint`, `make test`, `make test-portable-schema` (migracja 0009 na `postgres:17`), migracja Drift v5 → v6 na telefonie, ręczny test na telefonie (`make phone`): szukanie online/offline, skan z cache bez sieci, komunikat przy niedostępnym OFF, NFR-001 (skan ≤ 4 s p95) z OFF na żywo.

## Done when
- `/v1/products/search` i `/v1/products/barcode/{code}` zwracają own, shared, potem OFF na żywo (Polska wyżej) z `off_unavailable`; w Postgresie nie ma wierszy `source = 'off'`, a `cmd/offsync` i kod importu nie istnieją.
- Telefon zapisuje każdy produkt OFF z odpowiedzi do `off_products` (limit 10000, ochrona logged/ulubionych/ostatnich), szuka w nim offline i przy niedostępnym OFF, skanuje z niego bez sieci, czyści go przy wylogowaniu i usunięciu konta.
- `make lint`, `make test`, `make check-contract`, `make test-portable-schema` przechodzą.
- Docs z `[docs to update]` opisują nowy przepływ.
- User action: ustawić zmienną repozytorium `OFF_CONTACT` (opcjonalnie, np. adres kontaktowy do User-Agent).
- User action: uruchomić **Deploy API** (migracja 0009 i `--max-instances 1`), potem w Supabase SQL editor `VACUUM FULL public.products;` i sprawdzić rozmiar `select pg_size_pretty(pg_total_relation_size('public.products'));`.
- User action: zbudować nowe APK (**Build mobile**) i przetestować na telefonie.
