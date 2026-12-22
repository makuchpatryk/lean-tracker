# Fix: Mobile cleanup (apps/mobile)
Source: review.md R1, R2, R3, R4, R5, R6, R7, R8

## Goal
Dziennik po powrocie z tła idzie za lokalną datą, więc nowy wpis nie trafia na wczoraj (R1). Powtórzone reguły i bloki kodu mają jedno źródło, a martwy kod i nieaktualny opis znikają, bez zmiany zachowania aplikacji (R2-R8).

## Approach
- **[decision]** `SelectedDate` pamięta ostatnie „dziś" (`_today`) i dostaje metodę `followToday()`: jeśli `state == _today`, przechodzi na nową datę z zegara; `_today` aktualizuje się zawsze. Dzień inny niż dzisiejszy zostaje. Rejected: flaga „użytkownik zmieniał dzień". (Q6)
- **[decision]** `followToday()` jest wołane tylko przy powrocie z tła, w istniejącym `AppLifecycleListener`. Rejected: timer do północy. (Q5)
- **[decision]** `isOffline(DioException)` żyje w nowym `lib/network/`; każdy adapter mapuje wynik na swój typ. Rejected: `kernel/` (musi być bez frameworków), interceptor w `app/http_client.dart` (więcej zmian). (Q1)
- **[decision]** `decodeOrNull` żyje w module `sync` i jest eksportowany przez `sync.dart`, który wszystkie 6 źródeł już importuje. (Q2)
- **[decision]** Reguły trybów formularza są w enumie `ProductFormMode`, widget je tylko czyta. Rejected: osobna klasa sealed (więcej kodu). (Q4)
- **[fit]** Zaokrąglanie idzie do `kernel/` (czysta funkcja), a reguła BR-003 zostaje w `diary/domain/quantity.dart`; formularz i sync używają tej samej `isQuantity`. (review.md R2)
- **[trade-off]** `api_sync.dart` i `api_products.dart` zachowują własne `on FormatException` / `on TypeError`: kod async, inny wynik (`Failed`, nie `null`) i tylko dwie kopie. (Q2)
- **[trade-off]** `confirmDialog` nie ma parametru `destructive`, choć proponuje go R5: dziś wszystkie dialogi wyglądają tak samo, a code-quality.md odradza flagi bool. (Q3)
- **[docs to update]** `.ai-flow/docs/architecture.md`: „Directory layout", „Shared building blocks" i tabela „Dependency rules" (`lib/network/` tylko dla `infrastructure`). (Q1)

## Steps
Ścieżki kodu i testów są względem `apps/mobile/`.

1. [x] `lib/diary/presentation/diary_providers.dart`: dodaj w `SelectedDate` pole `_today` (ustawiane w `build()`) i metodę `followToday()`. Testy w nowym `test/diary/presentation/selected_date_test.dart`. (R1)
2. [x] `lib/app/app.dart`: w `onStateChange`, przy `resumed`, wywołaj `ref.read(selectedDateProvider.notifier).followToday()`. W `test/app/app_test.dart` dodaj do `pumpApp` opcjonalny `FakeClock` i test powrotu z tła po północy. (R1)
3. [x] Dodaj `lib/kernel/rounding.dart` z `roundToOneDecimal` i użyj go w `lib/diary/domain/quantity.dart` oraz `lib/products/domain/product_values.dart`; usuń obie prywatne kopie. Test w `test/kernel/rounding_test.dart`. (R2)
4. [x] `lib/diary/domain/quantity.dart`: dodaj `bool isQuantity(double)` (skończona, w zakresie `Limits`, najwyżej jedno miejsce po przecinku z tolerancją 1e-9). Użyj jej w `parseQuantity` i w `lib/diary/infrastructure/drift_entries_sync_source.dart` zamiast `_isQuantity`; usuń zbędny import `Limits`. Testy w `test/diary/domain/quantity_test.dart`. (R2)
5. [x] Dodaj `lib/network/dio_errors.dart` z `bool isOffline(DioException)` i użyj go w `api_products.dart` (`remoteFailure`), `api_sync.dart` (`_failure`, obsługa 401 bez zmian) i `api_account.dart`. Test w `test/network/dio_errors_test.dart`. (R3)
6. [x] Zaktualizuj `.ai-flow/docs/architecture.md` o `lib/network/` w trzech miejscach wymienionych w Approach. (R3)
7. [x] Dodaj `lib/sync/infrastructure/decode_or_null.dart` z `T? decodeOrNull<T>(T Function(Map<String, Object?>) fromJson, Map<String, Object?> json)`, wyeksportuj w `lib/sync/sync.dart` i użyj w `_parse` sześciu źródeł sync: entries, meals, favorites, own products, recents, goals. Test w `test/sync/infrastructure/decode_or_null_test.dart`. (R4)
8. [x] Przenieś `_snapshotOf` do `lib/products/infrastructure/product_snapshot_codec.dart` jako `snapshotJson(String stored)`; użyj w źródłach favorites i recents, usuń obie kopie. Test w `test/products/infrastructure/product_snapshot_codec_test.dart`. (R4)
9. [x] Dodaj `lib/ui/confirm_dialog.dart`: `Future<bool> confirmDialog(BuildContext context, {required String title, String? body, required String confirmLabel})`; Anuluj i zamknięcie dialogu dają `false`. Użyj w `copy_meal_screen.dart`, `entry_form_screen.dart` (`_delete`), `product_form_screen.dart` (`_delete`) i `unsent_changes_dialog.dart` (sygnatura `showUnsentChangesDialog` bez zmian). (R5)
10. [x] Usuń `Limits.quantityDecimals` z `lib/kernel/limits/limits.dart` oraz `AppRadii.iconButton` i `AppRadii.navBar` z `lib/ui/tokens.dart`. Stałe `Limits.sync*` zostają. (R6)
11. [x] `lib/settings/presentation/settings_screen.dart`: popraw opis klasy, żeby wymieniał obecne sekcje (cele, posiłki, synchronizacja, przypomnienia, język i motyw, o aplikacji, wylogowanie, usunięcie konta), bez milestone'ów. (R7)
12. [x] `lib/products/presentation/product_form_screen.dart`: przenieś do `ProductFormMode` reguły trybu: czy zapis produktu jest domyślnie włączony (create i edit tak, entryValues nie), czy widać checkbox (nie w edit), czy można usunąć (tylko edit), tytuł i etykietę przycisku. Stan `_saveAsProduct` startuje z wartości enuma, więc sam mówi, czy formularz zapisuje produkt; usuń `editing`, `valuesOnly`, `saving` i `when !_saveAsProduct`. Test reguł w `test/products/presentation/product_form_mode_test.dart`. (R8)
13. [ ] Uruchom `make lint-dart` i `make types`, popraw zgłoszenia. Nie uruchamiaj testów Dart. (R1, R2, R3, R4, R5, R6, R7, R8)

## Edge cases and risks
- Dziennik pokazuje dzień inny niż dzisiejszy -> zostaje po powrocie z tła. (Q6)
- Użytkownik odszedł strzałkami i wrócił na dziś -> Dziennik dalej idzie za zegarem. (Q6)
- Wczoraj wybrano jutrzejszy dzień, a po północy jest on dniem dzisiejszym -> dzień zostaje, a `_today` się aktualizuje, więc następnej nocy Dziennik znów idzie za zegarem. (Q6)
- Aplikacja otwarta na ekranie przez północ -> dzień zmieni się dopiero przy następnym powrocie z tła. (Q5)
- Formularz dodawania otwarty przed północą -> zachowuje datę z trasy; nowe formularze z Dziennika dostają dzisiejszą. (Q7)
- NaN lub nieskończoność z sync -> `isQuantity` sprawdza `isFinite` przed zaokrągleniem, bo `round()` rzuca wyjątek. (review.md R2)
- 401 w `api_sync` -> nadal rozróżnia usunięte konto i brak autoryzacji; `isOffline` obejmuje tylko cztery typy z R3. (review.md R3)
- **[risk]** Refaktoryzacja zmieni zachowanie, a testy nie będą uruchomione - lint i typy po zmianach, potem ręczne sprawdzenie na telefonie. (Q8)

## Tests
Testy są pisane razem z kodem i nieuruchamiane w tym planie. (Q8, Q9)

- `followToday`: dziś przechodzi na nowy dzień, inny dzień zostaje, powrót strzałkami na dziś liczy się jako dziś, wybrany wcześniej dzień po północy znów idzie za zegarem - `test/diary/presentation/selected_date_test.dart`, krok 1 (Q9)
- Powrót z tła po północy pokazuje dzisiejszą datę - `test/app/app_test.dart`, krok 2 (Q9)
- `roundToOneDecimal` - `test/kernel/rounding_test.dart`, krok 3 (Q9)
- `isQuantity`: granice, dwa miejsca po przecinku, NaN i nieskończoność - `test/diary/domain/quantity_test.dart`, krok 4 (Q9)
- `isOffline`: cztery typy dają true, `badResponse` i `cancel` false - `test/network/dio_errors_test.dart`, krok 5 (Q9)
- `decodeOrNull`: poprawny JSON, `FormatException`, `TypeError` - `test/sync/infrastructure/decode_or_null_test.dart`, krok 7 (Q9)
- `snapshotJson`: obiekt, JSON niebędący obiektem, zepsuty tekst - `test/products/infrastructure/product_snapshot_codec_test.dart`, krok 8 (Q9)
- Reguły każdego z trzech trybów - `test/products/presentation/product_form_mode_test.dart`, krok 12 (Q9)
- `confirmDialog` (krok 9) pokrywają istniejące testy ekranów, bez nowego testu. (Q9)
- For the `test` stage: pełny `make test-dart`, tylko na życzenie użytkownika.

## Done when
- Po powrocie z tła po północy Dziennik, który pokazywał „dziś", pokazuje nową datę, a wpis dodany z Dziennika ma tę datę; ręcznie wybrany inny dzień zostaje.
- `_roundToOneDecimal`, `_isQuantity` i `_snapshotOf` nie występują w `lib/`, a `DioExceptionType.connectionTimeout` występuje (poza `lib/gen/`) tylko w `lib/network/dio_errors.dart`.
- Sześć źródeł sync nie ma własnego `on TypeError`, a cztery miejsca z R5 używają `confirmDialog`.
- `quantityDecimals`, `AppRadii.iconButton` i `AppRadii.navBar` nie istnieją, a opis `SettingsScreen` nie wspomina M2 ani M7.
- `product_form_screen.dart` nie ma flag `editing`, `valuesOnly` i `saving`.
- `make lint-dart` i `make types` przechodzą.
- User action: sprawdź na telefonie (`make phone`) powrót do aplikacji po zmianie dnia, trzy tryby formularza produktu, usuwanie wpisu i produktu, kopiowanie posiłku, wylogowanie z niewysłanymi zmianami i synchronizację.
