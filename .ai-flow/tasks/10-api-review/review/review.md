# Review: 10-api-review — globalny przegląd warstwy API (apps/api)

## Round 1

Reviewed 2026-12-19 16:09 — scope: paths `apps/api` (całość, czytana w pełni: cmd, internal bez gen, db/migrations, openapi.yaml, Dockerfile, lint config) — workspace: feature/09-off-live-lookup (bieżący checkout, czysty) — checks: none

Założenie (opis zadania): globalnie sprawdzić, czy API jest dobrze zrobione, czy ma błędy i czy jest zgodne z `.ai-flow/docs/`.

Sprawdzone i zgodne (bez uwag): kierunek zależności między warstwami (domain → kernel; application → own domain + kernel; transport bez infrastructure i SQL), moduły nie importują `platform/`, kompozycja w `cmd/api` (AD11), błędy mapowane tylko w transport (AD5), user z tokena (AD8), bramka JWT + `userregistry` i `401 ACCOUNT_DELETED` poza `DELETE /v1/account` (AD17, AD19), sync: advisory lock + SAVEPOINT per rekord, snapshot przy pull, poprawne cięcie strony przy scalaniu sklepów (AD16), OFF: cache 1 h / 24 h / 2000, hamulec 8/80 na minutę, pauza 5 min po 429, `off_unavailable` zamiast błędu (AD13), SQL tylko z parametrami i z jawnymi kolumnami, migracje forward-only i kompatybilne wstecz, `kernel/limits` trzymane z kontraktem testem (AD6), kontrakt API i kopia mobilna identyczne, sekrety tylko z env i nielogowane, body HTTP zamykane.

Uwaga: `09-off-live-lookup/implement/log.md` (E99, E117) mówi, że kod Go po zmianach OFF nie był kompilowany ani testowany w implement, a w tym review checki nie zostały uruchomione. Brak findingu z checków nie znaczy, że przechodzą.

### Minor
- [x] R1 Wartości z Open Food Facts nie są zaokrąglane do jednego miejsca po przecinku, a serwer zapisuje je w kolumnach `numeric(…,1)` — `apps/api/internal/products/internal/domain/off.go:48` -> fix-review-1.md
  - Source: code-quality.md, "Single sources of truth" (schemat bazy `apps/api/db/migrations/`) i "Boundaries"; ARCHITECTURE AD13 (API jest jedynym źródłem produktów OFF dla telefonu); migracje `0002_products.sql`, `0003_diary_entries.sql` (`kcal_per_100 numeric(6,1)`, makro `numeric(5,1)`, `serving_size numeric(7,1)`)
  - Issue: `MapOFF` przepisuje liczby z OFF bez zaokrąglenia (np. `proteins_100g = 3.45`, `serving_quantity = 33.33`). Telefon bierze je 1:1 (`apps/mobile/lib/products/infrastructure/api_products.dart:62`), robi z nich snapshot wpisu i wysyła go przez sync. Postgres po cichu zaokrągla snapshot do 1 miejsca (3.45 → 3.5), push przyjmuje rekord bez `server_versions`, więc telefon, który dodał wpis, ma 3.45, a każde inne urządzenie po pull dostaje 3.5. Przed zadaniem 09 serwer oddawał OFF z tych samych kolumn `numeric(…,1)`, więc ten rozjazd nie występował. Własne produkty są zaokrąglane na telefonie ("like the server stores them", `product_values.dart:82`), a produkty OFF nie są.
  - Evidence: `Kcal: withinRange(r.Kcal, limits.ProductKcalMin, limits.ProductKcalMax), Protein: zeroIfMissing(r.Protein, ...)` (bez zaokrąglenia), przy `kcal_per_100 numeric(6,1) not null` / `protein_per_100 numeric(5,1) not null` w `diary_entries`
  - Expected: Wartości produktu OFF, które API zwraca w `/v1/products/search` i `/v1/products/barcode/{code}` (kcal, białko, tłuszcz, węglowodany na 100 i serving_size), mają tę samą precyzję, z jaką serwer zapisuje snapshot wpisu (1 miejsce po przecinku), więc wpis zalogowany z produktu OFF ma te same wartości na telefonie, który go dodał, i na serwerze oraz innych urządzeniach. Test domeny pokrywa wartość z więcej niż jednym miejscem po przecinku.
  - Why: Sumy dnia i tygodnia różnią się między urządzeniami jednego użytkownika (drobnie, ale stale i bez sygnału), a różnica nigdy się nie wyrównuje, bo rekord nie wraca do telefonu-autora jako `server_versions`.

- [x] R2 Opis `DELETE /v1/account` w kontrakcie nie wymienia posiłków (meals), które endpoint też usuwa — `apps/api/openapi.yaml:94` -> fix-review-1.md
  - Source: code-quality.md, "Single sources of truth" (kontrakt `apps/api/openapi.yaml` jest źródłem prawdy dla tras); ARCHITECTURE AD20 (meals jako kolekcja sync od zadania 07); review "docs that the change made stale"
  - Issue: Zadanie 07 dodało tabelę `public.meals` i jej usuwanie w `account/internal/infrastructure/user_data.go:41` (`delete from public.meals where user_id = $1::uuid`), ale opis operacji w kontrakcie nadal wymienia tylko pięć rodzajów danych.
  - Evidence: `Deletes the user's rows (own products, diary entries, favorites, recents, settings) and marks the account`
  - Expected: Opis `DELETE /v1/account` w `apps/api/openapi.yaml` wymienia wszystkie rodzaje danych użytkownika, które endpoint usuwa (razem z posiłkami), a kopia `apps/mobile/openapi.yaml` jest identyczna (`make check-contract`).
  - Why: Kontrakt jest źródłem prawdy dla klientów i polityki prywatności (BR-016: konto usuwane razem ze wszystkimi danymi). Niepełny opis wprowadza w błąd co do zakresu usuwanych danych.

- [x] R3 Martwy kod w module products po zadaniach 06–09 — `apps/api/internal/products/internal/domain/product.go:94` -> fix-review-1.md
  - Source: code-quality.md, YAGNI ("Delete code with no caller") i SOLID I ("small, focused ports")
  - Issue: (a) `domain.ErrNotFound` nie ma żadnego użycia (od D-77 nie ma trasy produktu po id). (b) `domain.Visible` (`product.go:178`) jest używane tylko w testowych fake'ach (`application/fakes_test.go:32`, `transport/handler_test.go:46`); prawdziwa reguła widoczności siedzi w SQL (`repository.go`, stała `visible`), więc kod produkcyjny jej nie wywołuje. (c) Port `infrastructure.DB` (`repository.go:35-41`, publicznie jako `products.DB`) wymaga `QueryRow` i `Exec`, a `Repository` woła tylko `Query` i `Begin`.
  - Evidence: `var ErrNotFound = errors.New("products: not found")`; `func Visible(p Product, userID string) bool {`; `QueryRow(ctx context.Context, sql string, args ...any) pgx.Row` / `Exec(ctx context.Context, sql string, arguments ...any) (pgconn.CommandTag, error)` w `type DB interface`
  - Expected: W pakietach produkcyjnych modułu products nie ma eksportowanych symboli bez wywołania w kodzie produkcyjnym, a port bazy, który przyjmuje `products.New`, deklaruje tylko metody, których repozytorium używa. Testy, które dziś opierają się na `domain.Visible`, nadal sprawdzają widoczność produktów (BR-001, BR-009).
  - Why: Martwy `ErrNotFound` sugeruje ścieżkę błędu, której nie ma. `Visible` wygląda na źródło reguły, a nim nie jest (fake'i testowe mogą rozjechać się z SQL bez sygnału). Za szeroki port utrudnia podmianę i testy.

### Cosmetic
- R4 `ErrorCode` w kontrakcie zawiera kody, których nie zwraca żadna trasa — `apps/api/openapi.yaml:126`
  - Source: code-quality.md, YAGNI i "Single sources of truth" (kody błędów w kontrakcie)
  - Issue: `PRODUCT_NOT_FOUND` nie jest używany ani w API, ani w aplikacji (poza wygenerowanym klientem). `DUPLICATE_BARCODE` i `FORBIDDEN` jako kod błędu całej odpowiedzi nie występują: oba żyją w osobnym `SyncRejectionCode`. To pozostałość po trasach produktów usuniętych w D-77.
  - Evidence: `enum: [UNAUTHORIZED, VALIDATION_ERROR, PRODUCT_NOT_FOUND, DUPLICATE_BARCODE, FORBIDDEN, INTERNAL_ERROR, ACCOUNT_DELETED, ACCOUNT_DELETE_FAILED]`
  - Expected: `ErrorCode` zawiera tylko kody, które jakaś trasa zwraca w `Error`, albo kontrakt mówi, dlaczego pozostałe zostają.
  - Why: Klient generuje i obsługuje kody, które nigdy nie przyjdą.
  - (not selected)

- R5 Nieaktualny komentarz i nazwa pola niezgodna z kontraktem — `apps/api/internal/sync/sync.go:74`
  - Source: ARCHITECTURE AD19 (konto usunięte = `deleted_at` w `public.users`, nie brak w Auth); komentarz `products/internal/domain/sync.go:16` ("named as in the contract")
  - Issue: (a) `sync.go:74` opisuje `ErrAccountGone` jako użytkownika, który "no longer exists in Auth", a od zadania 06 jest to konto z `deleted_at` w `public.users` (`sync/internal/infrastructure/users.go`). (b) `FieldTimestamp Field = "timestamp"` (`products/internal/domain/sync.go:22`) jest w bloku "named as in the contract", ale w `SyncRecent` to pole nazywa się `last_used_at`, więc powód odrzucenia brzmi `timestamp is required`.
  - Evidence: `// ErrAccountGone is what a sync request answers when the user in the token no longer exists in Auth.`; `FieldTimestamp  Field = "timestamp"`
  - Expected: Komentarz `ErrAccountGone` opisuje obecną regułę (konto oznaczone jako usunięte w `public.users`), a nazwa pola w powodzie odrzucenia recents jest nazwą z kontraktu.
  - Why: Myląca dokumentacja kodu i komunikat walidacji z nazwą pola, której nie ma w kontrakcie.
  - (not selected)

Verdict: changes requested (3 items)
