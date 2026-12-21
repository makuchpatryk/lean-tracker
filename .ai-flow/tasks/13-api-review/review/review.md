# Review: 13-api-review — przegląd warstwy API (apps/api)

## Round 1

Reviewed 2026-12-21 19:09 — scope: paths `apps/api` (parametr `api`; całość czytana w pełni: cmd, internal bez `gen`, db/migrations, openapi.yaml, Dockerfile, go.mod, lint config) — workspace: main (bieżący checkout, czysty) — checks: Tests, Lint (Types: brak osobnej komendy)

Założenie: brak opisu zadania, przegląd tylko względem `.ai-flow/docs/` i poprawności.

Checki: `make lint-go` pass (0 issues); `make test-go` pass (24 pakiety ok; testy DB pominięte bez `REQUIRE_TEST_DB`); `make test-go-db` error: lokalny Postgres nie działał (connection refused na `localhost:54322`), więc testy DB nie sprawdziły żadnej logiki. Brak findingu z testów DB nie znaczy, że przechodzą.

Sprawdzone i zgodne (bez uwag): kierunek zależności warstw (domain → kernel; application → własna domain + kernel; transport bez infrastructure i SQL; infrastructure bez transport), moduły nie importują `platform/`, kompozycja w `cmd/api` (AD11), błędy mapowane tylko w transport (AD5), user z tokena przez `requestuser` (AD8), bramka JWT (ES256/RS256, wymagane `exp`, `aud`, `sub` jako UUID) + `userregistry` z `401 ACCOUNT_DELETED` poza `DELETE /v1/account` (AD17, AD19), sync: advisory lock + SAVEPOINT na rekord, snapshot repeatable read przy pull, poprawne scalanie i cięcie strony po `server_seq`, LWW z clampem i `Unchanged` dla ponowionego pusha (AD16), usuwanie konta pod tym samym advisory lockiem i tombstone w `public.users`, OFF: cache 1 h / 24 h / 2000 (LRU), hamulec 8/80 na minutę, pauza 5 min po 429, `off_unavailable` zamiast błędu, timeout 3 s, limit body, bez logowania zapytania (AD13), zaokrąglanie wartości OFF do 1 miejsca, zapytanie 2-znakowe tylko z bazy, SQL wyłącznie z parametrami i jawnymi kolumnami, `ILIKE` z escapowaniem, `statement_timeout` wyszukiwania, migracje forward-only i kompatybilne wstecz, walidacja domeny zgodna z checkami bazy (nazwy, kody kreskowe, zakresy, meal id/nazwa po trimie), `kernel/limits` trzymane z kontraktem testem (AD6), kontrakt i kopia mobilna identyczne, konfiguracja walidowana i zgodna z `.env.example`, sekrety tylko z env i nielogowane, body HTTP zamykane, wersja Go w Dockerfile i go.mod zgodna z `GO_IMAGE`.

### Medium
- [x] R1 Pole `Product.DeletedAt` w domenie products jest zawsze puste w kodzie produkcyjnym — `apps/api/internal/products/internal/domain/product.go:90` -> fix-review-1.md
  - Source: code-quality.md, YAGNI ("Delete code with no caller") i "Principle of least surprise"; ARCHITECTURE AD13 (serwer nie trzyma produktów OFF, `Repository` zwraca tylko widoczne produkty)
  - Issue: Każde zapytanie `Repository` (`repository.go`, stała `visible`: `deleted_at is null and ...`) odfiltrowuje usunięte produkty, a `scanProduct` mimo to czyta kolumnę `deleted_at` do `p.DeletedAt` (`repository.go:61`, `:75`). Żaden kod produkcyjny tego pola nie czyta; korzystają z niego tylko fake'i testowe (`transport/handler_test.go:52`: `p.DeletedAt == nil && canSee(p, userID)`, `repository_test.go:169`). Komentarz pola obiecuje regułę ("such a product is invisible to users"), której pole nie egzekwuje: robi to SQL.
  - Evidence: `// DeletedAt is set for a deleted own product; such a product is invisible to users.` / `DeletedAt *time.Time` oraz `serving_size::float8, is_shared, updated_at, deleted_at` w `columns`
  - Expected: Model produktu w domenie products nie ma pola, którego kod produkcyjny nie ustawia na nic poza nil ani nie czyta, a zapytania wyszukiwania i kodu kreskowego nie pobierają kolumny, której wynik jest zawsze pusty. Testy (fake'i i test repozytorium) nadal sprawdzają, że usunięty produkt nie jest widoczny (BR-001, BR-009).
  - Why: Martwe pole sugeruje, że widoczność usuniętych produktów rozstrzyga domena, a nie SQL; fake'i testowe opierają się na nim i mogą rozjechać się z prawdziwą regułą w `visible` bez sygnału.

### Nice to have
- R2 Nieaktualne komentarze po migracji `0009` i po AD19 — `apps/api/internal/account/internal/infrastructure/user_data.go:33`
  - Source: code-quality.md, "Comments" i "Principle of least surprise"; ARCHITECTURE AD13 (migracja `0009` usunęła wiersze OFF), AD19 (konto usunięte = `deleted_at` w `public.users`)
  - Issue: (a) `user_data.go:33-34` mówi, że wiersze Open Food Facts nie mają właściciela i zostają, a od `0009` serwer nie ma żadnych wierszy OFF. (b) `products/internal/domain/product.go:35` mówi, że kolumna `manual_fields` przechowuje nazwy pól, a API zapisuje tam zawsze `'[]'` (`own_products_store.go:87`) i nigdzie jej nie czyta; kolumna została tylko dla poprzedniej wersji API. (c) `sync/sync.go:74` opisuje `ErrAccountGone` jako użytkownika, który "no longer exists in Auth", a od zadania 06 jest to konto z `deleted_at` w `public.users` (`sync/internal/infrastructure/users.go`).
  - Evidence: `Open Food Facts rows have no owner and stay.`; `// Product fields. The manual_fields column stores these names.`; `// ErrAccountGone is what a sync request answers when the user in the token no longer exists in Auth.`
  - Expected: Te komentarze opisują obecny stan: brak wierszy OFF na serwerze, `manual_fields` jako kolumna zostawiona dla poprzedniej wersji API, konto usunięte jako tombstone w `public.users`.
  - Why: Komentarze wprowadzają w błąd co do danych w bazie i reguły usuniętego konta.
  - (not selected)

- R3 Powód odrzucenia recents używa nazwy pola spoza kontraktu — `apps/api/internal/products/internal/domain/sync.go:22`
  - Source: komentarz `products/internal/domain/sync.go:16` ("named as in the contract"); kontrakt `SyncRecent.last_used_at`; wcześniej zgłoszone jako R5(b) w `10-api-review` (not selected)
  - Issue: `FieldTimestamp Field = "timestamp"` stoi w bloku pól "named as in the contract", ale w `SyncRecent` pole nazywa się `last_used_at`, więc powód odrzucenia brzmi `timestamp is required`.
  - Evidence: `FieldTimestamp  Field = "timestamp"`
  - Expected: Powód odrzucenia recents bez czasu użycia nazywa pole tak jak kontrakt.
  - Why: Komunikat walidacji wskazuje pole, którego nie ma w kontrakcie.
  - (not selected)

- R4 `ErrorCode` w kontrakcie zawiera kody, których nie zwraca żadna trasa — `apps/api/openapi.yaml:126`
  - Source: code-quality.md, YAGNI i "Single sources of truth" (kody błędów w kontrakcie); wcześniej zgłoszone jako R4 w `10-api-review` (not selected)
  - Issue: `PRODUCT_NOT_FOUND` nie jest używany ani w API, ani w aplikacji (poza wygenerowanym klientem). `DUPLICATE_BARCODE` i `FORBIDDEN` jako kod całej odpowiedzi `Error` nie występują: żyją w osobnym `SyncRejectionCode`.
  - Evidence: `enum: [UNAUTHORIZED, VALIDATION_ERROR, PRODUCT_NOT_FOUND, DUPLICATE_BARCODE, FORBIDDEN, INTERNAL_ERROR, ACCOUNT_DELETED, ACCOUNT_DELETE_FAILED]`
  - Expected: `ErrorCode` zawiera tylko kody, które jakaś trasa zwraca w `Error`, albo kontrakt mówi, dlaczego pozostałe zostają.
  - Why: Klienci generują i obsługują kody, które nigdy nie przyjdą.
  - (not selected)

Verdict: changes requested (1 items)
