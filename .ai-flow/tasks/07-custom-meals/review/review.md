# Review: Własne posiłki: 5 domyślnych, edytowalna lista

## Round 1

Reviewed 2026-12-14 22:10 — scope: commity d1b8c30, b6239d6, 54923d6 (main..HEAD) — workspace: feature/07-custom-meals — checks: none

### Minor
- [x] R1 Reguła "id posiłku ma 1 do 64 znaków" skopiowana w 6 miejscach — apps/mobile/lib/diary/infrastructure/drift_entry_repository.dart:193 -> fix-review-1.md
  - Source: code-quality.md, DRY ("extract on the third copy"); plan.md, Approach (limity)
  - Issue: ten sam warunek na długość id jest napisany osobno w `_isMealId` (`drift_entry_repository.dart:193`), w `drift_entries_sync_source.dart:144`, w `drift_meals_sync_source.dart:136`, w `router.dart:401` oraz w Go: `entry.go:115` (`checkMeal`) i `meal.go:40` (`ValidateMeal`).
  - Evidence: `id.runes.length >= Limits.mealIdMin && id.runes.length <= Limits.mealIdMax`
  - Expected: po jednej funkcji sprawdzającej id posiłku na stronę (Dart: przy `Meal` w `domain/meal.dart`; Go: w domenie `diary`), a wszystkie powyższe miejsca jej używają. Zachowanie bez zmian.
  - Why: zmiana limitu wymaga poprawek w 6 miejscach; łatwo pominąć jedno i rozjechać walidację telefonu z serwerem.
- [x] R2 Reguła nazwy posiłku skopiowana w sync source — apps/mobile/lib/diary/infrastructure/drift_meals_sync_source.dart:131 -> fix-review-1.md
  - Source: code-quality.md, DRY (jedno źródło wiedzy); architecture.md (reguły w `domain`)
  - Issue: `_parse` liczy `nameOk` ręcznie (trim, 1 do 40 znaków), a ta sama reguła jest w `cleanMealName` (`domain/meal_list.dart:17`).
  - Evidence: `final nameOk = name == null || (name.runes.length >= Limits.mealNameMin && name.runes.length <= Limits.mealNameMax);`
  - Expected: sync source używa `cleanMealName` (infrastructure może importować własną domenę); jedna implementacja reguły nazwy w Dart.
  - Why: dwie wersje tej samej reguły mogą się rozjechać (np. inne liczenie znaków).
- [x] R3 Nieużywane pole `meal` w `MealCard` — apps/mobile/lib/diary/presentation/meal_card.dart:19 -> fix-review-1.md
  - Source: code-quality.md, YAGNI ("Delete code with no caller")
  - Issue: karta dostaje `UserMeal meal`, ale `build` czyta tylko `index`, `name`, `entries`, `total`; `meal` nie jest nigdzie używane.
  - Evidence: `required this.meal,` / `final UserMeal meal;` (brak odczytu `meal` w klasie)
  - Expected: `MealCard` nie ma parametru `meal`; wywołujący (`diary_screen.dart`) i testy go nie podają.
  - Why: martwy parametr wprowadza w błąd (wygląda, jakby nazwa lub kolor brały się z niego).
- [x] R4 `Meal.isDefault` nie ma wywołań w kodzie aplikacji — apps/mobile/lib/diary/domain/meal.dart:15 -> fix-review-1.md
  - Source: code-quality.md, YAGNI
  - Issue: getter jest używany tylko w teście (`test/diary/domain/diary_entry_test.dart:28`); żaden kod w `lib/` go nie czyta.
  - Evidence: `bool get isDefault => defaults.contains(this);`
  - Expected: getter usunięty razem z asercjami, które go sprawdzają (lub użyty tam, gdzie reguła go faktycznie wymaga).
  - Why: kod istniejący tylko dla testu.
- [x] R5 Szósta kopia tego samego boilerplate'u w sync source — apps/mobile/lib/diary/infrastructure/drift_meals_sync_source.dart:27 -> fix-review-1.md
  - Source: code-quality.md, DRY ("extract on the third copy"); plan.md krok 3
  - Issue: `watchPendingCount`, `pending`, `pendingKeys`, `markSynced`, `discard`, `clear` są prawie identyczne w 6 plikach (`drift_entries_`, `drift_own_products_`, `drift_favorites_`, `drift_recents_`, `drift_goals_`, `drift_meals_sync_source.dart`); ten task dodał szóstą kopię.
  - Evidence: `final count = _table.id.count(); final query = _db.selectOnly(_table)..addColumns([count])..where(_pending(_table));`
  - Expected: wspólna część (zapytania po `user_id` + `pending` dla tabeli z kluczem i `updated_at`) żyje w jednym miejscu, a każdy sync source podaje tylko tabelę, kolumnę klucza i mapowanie JSON. Zachowanie sync bez zmian (testy sync source przechodzą).
  - Why: każda poprawka (np. warunek `markSynced`) musi być powtórzona 6 razy.
- [x] R6 Pole "porcja" usunięte z formularza, ale kontroler zostaje — apps/mobile/lib/products/presentation/product_form_screen.dart:90 -> fix-review-1.md
  - Source: code-quality.md, YAGNI
  - Issue: formularz nie pokazuje już pola porcji, a `_serving` nadal jest tworzony, wypełniany (`:140`), przekazywany do `ProductDraft` i zwalniany. Błąd `ProductField.servingSize` nie ma gdzie się wyświetlić.
  - Evidence: `late final TextEditingController _serving;` / `servingSize: _serving.text,`
  - Expected: edycja produktu zachowuje jego porcję bez ukrytego kontrolera tekstowego, a tworzenie nie wysyła pustego pola; `ProductField.servingSize` i tekst `productErrorServing` zostają tylko jeśli coś ich jeszcze używa.
  - Why: ukryty stan formularza i martwa ścieżka błędu.

### Cosmetic
- R7 Dokumentacja `_SignedOutEntries` przejęta przez `_SignedOutMeals` — apps/mobile/lib/app/providers.dart:292
  - Source: code-quality.md, Comments
  - Issue: dwa bloki `///` stoją jeden pod drugim nad `_SignedOutMeals`; `_SignedOutEntries` straciła swój komentarz.
  - Evidence: `/// Stands in while nobody is signed in, so a screen ...` + `/// Stands in while nobody is signed in: no meals, ...`
  - Expected: każda klasa ma własny komentarz; stary opis wraca do `_SignedOutEntries`.
  - Why: mylący komentarz. (not selected)
- R8 Nieaktualne odwołanie w komentarzu Go — apps/api/internal/diary/internal/domain/entry.go:16
  - Source: code-quality.md, Comments
  - Issue: komentarz mówi "see Meal in meal.go", a `meal.go` ma `MealRecord`, nie `Meal`.
  - Evidence: `(see Meal in meal.go for the meals themselves)`
  - Expected: komentarz wskazuje `MealRecord`.
  - Why: mylące odwołanie. (not selected)
- R9 Ten sam warunek limitu posiłków dwa razy w `build` — apps/mobile/lib/diary/presentation/meals_screen.dart:72
  - Source: code-quality.md, Naming and style
  - Issue: `(meals.value?.length ?? 0) >= Limits.mealsMax` jest w linii 72 i 82.
  - Evidence: `if ((meals.value?.length ?? 0) >= Limits.mealsMax)`
  - Expected: jedna zmienna `atLimit` w `build`.
  - Why: powtórka w jednej funkcji. (not selected)

Verdict: changes requested (6 items)
