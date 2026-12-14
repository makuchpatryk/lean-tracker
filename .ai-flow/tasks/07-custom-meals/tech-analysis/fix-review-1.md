# Fix: Własne posiłki: 5 domyślnych, edytowalna lista
Source: review/review.md R1 R2 R3 R4 R5 R6

## Goal
Usunąć zbędny kod i powtórzenia znalezione w review rundy 1, bez zmiany zachowania aplikacji, API ani sync.

## Approach
- **[decision]** Reguła id posiłku ma jedno miejsce na aplikację: Dart `Meal.tryParse(String id)` (statyczna metoda extension type w `domain/meal.dart`, `null` poza 1-64 znakami), Go jedna funkcja w `diary/internal/domain` używana przez `checkMeal` i `ValidateMeal`. Domena może importować `kernel/limits` (architecture.md, dependency rules). (R1)
- **[decision]** `drift_meals_sync_source._parse` sprawdza nazwę przez `cleanMealName` z `domain/meal_list.dart`; `applyRemote` zapisuje tę oczyszczoną nazwę. (R2)
- **[decision]** Wspólne zapytania 5 sync source (`watchPendingCount`, `pending` bez mapowania JSON, `pendingKeys`, `markSynced`, `discard`, `clear`) idą do generycznego helpera Drift w `lib/sync/infrastructure/`, eksportowanego przez `sync/sync.dart`. Helper dostaje bazę, tabelę i kolumny (`user_id`, `pending`, `updated_at`, klucz) z zewnątrz i nie zna żadnego modułu. Każde źródło zachowuje `collection`, `keyOf`, `applyRemote`, `_toJson`, `_parse`. `DriftGoalsSyncSource` (jeden rekord) bez zmian. Rejected: helper tylko w `diary`, odrzucenie R5. (Q1)
- **[fit]** AD4: `sync` nie importuje modułów; helper jest generyczny po Drift, a moduły już importują `sync/sync.dart`. (Q1)
- **[decision]** Formularz produktu nie ma kontrolera `_serving`: trzyma porcję jako `double?` z produktu (edit) albo z `initialValues` (entryValues) i podaje ją do `ProductDraft.servingSize` jako tekst tylko przy budowie draftu (`''` gdy brak). `EditOwn` dalej waliduje draft, więc porcja przechodzi tę samą walidację. Rejected: usunięcie porcji z formularza (edycja kasowałaby porcję). (Q2)

## Steps
1. [x] R1, Dart: `Meal.tryParse` w `apps/mobile/lib/diary/domain/meal.dart`; użyć jej w `drift_entry_repository.dart` (usunąć `_isMealId`), `drift_entries_sync_source.dart:_parse`, `drift_meals_sync_source.dart:_parse` (id) i `app/router.dart:_mealAndDate` (usunąć import `kernel/limits` z routera, jeśli nie jest już potrzebny). Test w `test/diary/domain/meal_list_test.dart` lub nowym `meal_test.dart`: puste id, 64 i 65 znaków. (R1)
2. [x] R1, Go: funkcja sprawdzająca id posiłku w `apps/api/internal/diary/internal/domain/meal.go`; `checkMeal` (`entry.go`) i `ValidateMeal` jej używają, komunikaty błędów bez zmian. Testy w `meal_test.go`/`entry_test.go` przechodzą bez zmian. (R1)
3. [x] R2: `drift_meals_sync_source.dart` – `nameOk` zastąpione `cleanMealName`; `applyRemote` bierze nazwę z wyniku parsowania zamiast drugiego `trim()`. (R2)
4. [x] R3: usunąć parametr `meal` z `MealCard` (`meal_card.dart`) i z wywołania w `diary_screen.dart`. (R3)
5. [x] R4: usunąć `Meal.isDefault` z `meal.dart` i asercje w `test/diary/domain/diary_entry_test.dart:28-29` (test zostaje, jeśli sprawdza coś jeszcze; inaczej cały test). `Meal.defaults` zostaje. (R4)
6. [x] R5: helper w `apps/mobile/lib/sync/infrastructure/` (np. `drift_pending_rows.dart`) z zapytaniami z Approach, eksport w `lib/sync/sync.dart`. Przepiąć na niego `drift_meals_sync_source.dart`, `drift_entries_sync_source.dart`, `drift_own_products_sync_source.dart`, `drift_favorites_sync_source.dart`, `drift_recents_sync_source.dart`; zachować kolejność `pending` (`updated_at`, potem klucz) i warunek `markSynced` na `updated_at`. Recents: zachować to, czego używa jako `updated_at` (sprawdzić w pliku przed zmianą). (R5)
7. [x] R6: `product_form_screen.dart` – usunąć `_serving` (pole, init, wypełnianie w `didChangeDependencies`, dispose), dodać `double? _servingSize` z `widget.product?.servingSize ?? widget.initialValues?.servingSize`, `_draft` podaje go jako tekst lub `''`. Mapowanie `ProductField.servingSize` w `_error` zostaje (switch wyczerpujący). (R6)

## Edge cases and risks
- **[risk]** R5 dotyka wszystkich źródeł sync - regresja zatrzyma wysyłkę. Mitigation: istniejące testy `drift_*_sync_source_test.dart` i `api_sync_test.dart` przechodzą bez zmian; ręczny test sync na telefonie. (Q1)
- Porcja przy edycji: wartość już zapisana przechodzi przez tekst i walidację jak wcześniej, więc wynik jest ten sam co z kontrolerem. (Q2)

## Tests
- Nowy test `Meal.tryParse` - krok 1.
- Bez zmian, muszą przejść: Go `meal_test.go`, `entry_test.go`, `meals_decode_test.go`; Dart `drift_*_sync_source_test.dart`, `product_form_screen_test.dart`, `diary_screen_test.dart`, `diary_entry_test.dart` (po kroku 5).
- For the `test` stage: ręczny test sync (dwa urządzenia / reinstalacja) i edycji produktu z porcją na telefonie.

## Done when
- Warunek długości id posiłku występuje raz w Dart (`Meal.tryParse`) i raz w Go.
- `drift_meals_sync_source.dart` nie liczy długości nazwy samodzielnie.
- `MealCard` nie ma parametru `meal`; `Meal.isDefault` nie istnieje.
- 5 sync source nie zawiera własnych zapytań `watchPendingCount`/`pendingKeys`/`markSynced`/`discard`/`clear`.
- `product_form_screen.dart` nie ma `_serving`; edycja produktu z porcją ją zachowuje.
- `make lint` czysty; testy z sekcji Tests przechodzą.
