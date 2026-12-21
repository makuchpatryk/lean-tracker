# Fix: 13-api-review — przegląd warstwy API (apps/api)
Source: review/review.md R1

## Goal
Usunąć z domeny products martwe pole `Product.DeletedAt` i kolumnę `deleted_at` z zapytań wyszukiwania i kodu kreskowego, tak by o widoczności usuniętych produktów decydował tylko SQL repozytorium (filtr `visible`). Test DB nadal ma sprawdzać, że usunięty produkt nie jest widoczny.

## Approach
- **[decision]** Pole `DeletedAt` znika z `domain.Product`. Kolumna `deleted_at` znika z `columns` i ze `scanProduct` w `repository.go`. Filtr `visible` zostaje bez zmian, bo to on egzekwuje regułę (BR-001, BR-009, AD13). (review R1)
- **[decision]** Test DB oznacza produkt jako usunięty nowym helperem `mustMarkDeleted` (`update products set deleted_at = $2 where id = $1`) po `mustCreate`. `mustCreate` zawsze tworzy żywy produkt (`deleted_at` null), więc pozostałe wywołania się nie zmieniają. Odrzucone: parametr `deletedAt` w `mustCreate`, bo zmieniałby wszystkie wywołania. (Q1)
- **[decision]** Fake'i repozytorium w testach application i transport tracą warunek `p.DeletedAt == nil`. Fake trzyma tylko żywe produkty, tak jak mówi kontrakt portu `Repository`. Odrzucone: osobny zbiór usuniętych w fake'u, bo testowałby fake, a nie produkcję. (Q2)
- **[fit]** code-quality.md, YAGNI („Delete code with no caller”), „fakes over mocks” i SQL z jawnymi kolumnami. Sync stores (`own_products_store.go`) mają własne `deleted_at` w wire i nie są ruszane.

## Steps
1. [x] `apps/api/internal/products/internal/domain/product.go`: usunąć pole `DeletedAt` i jego komentarz z `Product`. Usunąć import `time` tylko wtedy, gdy przestanie być używany (`UpdatedAt` nadal go używa). (R1)
2. [x] `apps/api/internal/products/internal/infrastructure/repository.go`: usunąć `deleted_at` z `columns` i `&p.DeletedAt` z `row.Scan` w `scanProduct`. `visible` i komentarz pakietu bez zmian. (R1)
3. [x] `apps/api/internal/products/internal/infrastructure/repository_test.go`: `mustCreate` bez kolumny `deleted_at` w INSERT (bez parametru `p.DeletedAt`). Dodać helper `mustMarkDeleted(t, pool, id string, at time.Time)`, który ustawia `deleted_at`. W `TestDeletedOwnProductIsNotSearched` zamiast `p.DeletedAt = &now` wywołać `mustCreate`, a potem `mustMarkDeleted(t, pool, p.ID, now)`. Asercje bez zmian. (R1)
4. [x] `apps/api/internal/products/internal/application/fakes_test.go` (`visibleTo`) i `apps/api/internal/products/internal/transport/handler_test.go` (`visible`): warunek `p.DeletedAt == nil && canSee(p, userID)` zastąpić samym `canSee(p, userID)`. (R1)
5. [ ] Weryfikacja: `make lint-go` czysty i `make test-go` zielony, co kompiluje też testy DB. Wynik zapisać w `implement/log.md`. (R1)

## Edge cases and risks
- **[risk]** Zmiany w `repository_test.go` (helper i test usunięcia) kompilują się w `make test-go`, ale bez lokalnego Postgresa się tam nie wykonują. Mitigacja: `make test-go-db` jako akcja użytkownika w Done when. (Q3)

## Tests
- `TestDeletedOwnProductIsNotSearched` w `infrastructure/repository_test.go`, z nowym `mustMarkDeleted`, nadal dowodzi, że usunięty produkt nie wraca w `Search` ani w `ByBarcode` (BR-001, BR-009). Pokrywa krok 3. (Q1)
- Testy application i transport na fake'ach bez warunku `DeletedAt` pokrywają krok 4. (Q2)
- Dla etapu `test`: `make up` + `make test-go-db` (testy repozytorium na Postgresie). (Q3)

## Done when
- `domain.Product` nie ma pola `DeletedAt`, a `columns`/`scanProduct` nie czytają `deleted_at`.
- Żaden plik w `apps/api/internal/products` nie odwołuje się do `Product.DeletedAt` (grep pusty).
- `make lint-go` czysty i `make test-go` zielony.
- User action: `make up`, potem `make test-go-db`. `TestDeletedOwnProductIsNotSearched` i reszta testów repozytorium przechodzą.
