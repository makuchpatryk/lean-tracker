# Fix: 10-api-review — globalny przegląd warstwy API
Source: review/review.md R1, R2, R3

## Goal
API oddaje produkty OFF z precyzją 1 miejsca po przecinku, czyli tą, z jaką serwer zapisuje snapshot wpisu. Opis `DELETE /v1/account` w kontrakcie wymienia wszystkie usuwane dane. Moduł products nie ma martwego kodu ani za szerokiego portu bazy.

## Approach
- **[decision]** Zaokrąglenie wartości OFF (kcal, białko, tłuszcz, węglowodany na 100, serving_size) do 1 miejsca robi `MapOFF` w `products/internal/domain/off.go`, **przed** sprawdzeniem zakresów, metodą half away from zero (`math.Round`, jak Postgres `numeric`). Precyzja jest stałą w domain products z komentarzem o skali kolumn `numeric(…,1)`. Wartość, która po zaokrągleniu wychodzi poza zakres (np. kcal 9999.96 → 10000), liczy się jako brak, tak jak dziś. Rejected: zaokrąglanie w transport `toProduct` (reguła poza domain) i na telefonie (poza `apps/api`). (Q1)
- **[decision]** `domain.Visible` i `TestVisible` znikają. Fake'i testowe w application i transport filtrują widoczność własnym helperem testowym (own autora lub shared, bez usuniętych). Jedynym źródłem reguły zostaje SQL w `repository.go`, pokryty testami repo. Rejected: dodatkowy filtr `domain.Visible` w repozytorium (reguła w dwóch miejscach). (Q2)
- **[decision]** Po zmianie opisu w kontrakcie idą `make sync-contract` i `make gen-dart`, bo opis jest w komentarzu `apps/mobile/lib/gen/account/account_client.dart`. `gen-go` nie jest potrzebny, bo kod Go nie zawiera opisu. (Q3)
- **[fit]** Mapowanie OFF należy do domain (FR-007, ARCHITECTURE: business rules w domain). Kontrakt jest pierwszy, a wygenerowanych klientów nie edytuje się ręcznie (AD10, code-quality "Generated clients"). YAGNI: usuwamy kod bez wywołań. SOLID I: mały port. (Q1, Q2, Q3)

## Steps
1. [x] `apps/api/internal/products/internal/domain/off.go`: w `MapOFF` zaokrąglić `Kcal`, `Protein`, `Fat`, `Carbs` i `ServingQuantity` do 1 miejsca po przecinku przed `withinRange` / `zeroIfMissing` (nil zostaje nil). Dodać stałą precyzji (1) w domain products z komentarzem, że to skala kolumn `numeric(…,1)` snapshotu wpisu. Zaktualizować komentarz `MapOFF` (R1)
2. [x] `apps/api/internal/products/internal/domain/off_test.go`: testy `MapOFF`: białko 3.45 → 3.5, kcal 52.38 → 52.4, serving 33.33 → 33.3, makro 100.04 → 100 (w zakresie), kcal 9999.96 → poza zakresem po zaokrągleniu, więc brak kcal i `Complete() == false`, wartość z 1 miejscem bez zmian (R1)
3. [x] `apps/api/openapi.yaml`: w opisie `DELETE /v1/account` dopisać posiłki (meals) do listy usuwanych danych. Potem `make sync-contract`, `make gen-dart` (regeneruje `apps/mobile/lib/gen/account/account_client.dart`) i `make check-contract` (R2)
4. [x] `apps/api/internal/products/internal/domain/product.go`: usunąć `ErrNotFound` i `Visible` (z komentarzami). Usunąć nieużywany import `errors`, jeśli zostanie pusty. `apps/api/internal/products/internal/domain/product_test.go`: usunąć `TestVisible` (R3)
5. [x] `apps/api/internal/products/internal/application/fakes_test.go` i `apps/api/internal/products/internal/transport/handler_test.go`: zastąpić `domain.Visible(p, userID)` lokalnym helperem testowym (OFF albo own autora albo shared). Istniejące testy widoczności (`TestSearchOrdersOwnSharedOffAndHidesOthersPrivateProducts`, `TestSearchReturnsVisibleProductsOnly`) mają przechodzić bez zmian w asercjach (R3)
6. [x] `apps/api/internal/products/internal/infrastructure/repository.go`: port `DB` deklaruje tylko `Query` i `Begin`. Usunąć importy, które przestaną być potrzebne (`pgconn`, jeśli nieużywany w pliku). Sprawdzić, że `*pgxpool.Pool` w `cmd/api` i pule w testach repo nadal pasują do `products.DB` (R3)

## Edge cases and risks
- Wartość na granicy zakresu po zaokrągleniu (kcal 9999.96, makro 100.04, -0.04) jest sprawdzana dopiero po zaokrągleniu: poza zakresem znaczy brak (kcal: produkt odrzucony, makro: 0), w zakresie zostaje. (Q1)
- NaN / Inf odrzuca już `flexFloat`, więc zaokrąglenie dostaje tylko liczby skończone. (Q1)
- **[risk]** Wpisy z OFF zalogowane przed poprawką mają na telefonie-autorze 2 miejsca po przecinku, a cache `off_products` trzyma niezaokrąglone produkty. Mitigation: brak naprawy wstecz. Cache nadpisze się przy następnym search/scan, różnica we wpisach to ≤0.05 na 100 g, a hosted API nie było jeszcze wdrożone. (Q4)
- **[risk]** `make gen-dart` może przegenerować też inne pliki, jeśli były nieaktualne. Mitigation: w diffie zostawić tylko zmianę wynikającą z kontraktu, a resztę zgłosić użytkownikowi. (Q3)

## Tests
- Testy jednostkowe zaokrąglenia i granic w `apps/api/internal/products/internal/domain/off_test.go` - covers step 1 (Q1)
- Widoczność dalej pokryta: testy repo (`repository_test.go`: `TestOthersPrivateProductsAreInvisible`, `TestSharedProductDisappearsWhenUnshared`) i testy application/transport na fake'ach z helperem - covers steps 4-5 (Q2)
- `make check-contract` - covers step 3 (Q3)
- `/ai-flow:checks`: `make lint-go`, `make test-go`, `make test-go-db` (kompilacja całego API po zmianach portu i usunięciach) - covers steps 1-6

## Done when
- `MapOFF` oddaje wartości z co najwyżej 1 miejscem po przecinku, a testy z kroku 2 przechodzą.
- Opis `DELETE /v1/account` wymienia posiłki, `make check-contract` przechodzi, a `account_client.dart` jest przegenerowany.
- `grep -rn 'domain.Visible\|ErrNotFound' apps/api/internal/products` nic nie zwraca, a port `infrastructure.DB` ma tylko `Query` i `Begin`.
- `make lint-go` i `make test-go` przechodzą (oraz `make test-go-db` na lokalnej bazie).
