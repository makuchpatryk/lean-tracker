# Review: Mobile cleanup (apps/mobile)

## Round 1

Reviewed 2026-12-22 11:33 — scope: paths (apps/mobile, all of lib/ and test/) — workspace: main — checks: Lint, Types, Tests

Verified: none (first round). Pending: none.

### High
- [x] R1 Dziennik nie idzie za zegarem po północy — apps/mobile/lib/diary/presentation/diary_providers.dart:147 -> fix-review-1.md
  - Source: PRD BR-004 („domyślnie bieżąca lokalna data"), user answer „To bug".
  - Issue: `SelectedDate.build()` ustawia dzień raz, z zegara, przy pierwszym odczycie. `NotifierProvider` nie jest autoDispose, więc wartość żyje tak długo jak aplikacja. Po powrocie z tła po północy Dziennik dalej pokazuje wczoraj, a nowe wpisy idą na wczorajszy dzień. Powrót z tła (`app/app.dart:67-74`) tego nie resetuje.
  - Evidence: `LocalDate build() => LocalDate.of(ref.read(clockProvider).now());` (diary_providers.dart:153)
  - Expected: po powrocie do aplikacji, gdy użytkownik nie wybrał ręcznie innego dnia, Dziennik pokazuje dzisiejszą lokalną datę, a nowy wpis trafia na dzisiejszy dzień. Ręczny wybór dnia zostaje.
  - Why: wpis zapisany pod złą datą trafia do złego dnia sum i do podsumowania tygodnia.

### Medium
- [x] R2 Ta sama reguła zaokrąglenia do 0,1 w trzech miejscach — apps/mobile/lib/diary/domain/quantity.dart:44 -> fix-review-1.md
  - Source: code-quality.md, DRY („każda wiedza ma jedno źródło").
  - Issue: `_roundToOneDecimal` jest w `diary/domain/quantity.dart:44` i w `products/domain/product_values.dart:190`. Sync (`diary/infrastructure/drift_entries_sync_source.dart:164-170`, `_isQuantity`) powtarza regułę BR-003 zamiast użyć `parseQuantity`.
  - Evidence: `double _roundToOneDecimal(double value) => (value * 10).round() / 10;` (quantity.dart:44 i product_values.dart:190); `((q * 10).round() / 10 - q).abs() < 1e-9` (drift_entries_sync_source.dart:169).
  - Expected: jedna funkcja zaokrąglania do jednego miejsca po przecinku, w `kernel/`, używana przez oba moduły. Walidacja wpisu z sync korzysta z tej samej reguły co formularz.
  - Why: zmiana reguły w jednym miejscu nie zmieni drugiego.

- [x] R3 Mapowanie błędu Dio na offline/failed w trzech miejscach — apps/mobile/lib/products/infrastructure/api_products.dart:82 -> fix-review-1.md
  - Source: code-quality.md, DRY; AD5 (błędy mapowane raz, na brzegu).
  - Issue: ta sama lista typów (`connectionTimeout`, `sendTimeout`, `receiveTimeout`, `connectionError` → offline) jest w `products/infrastructure/api_products.dart:82-88` (`remoteFailure`), `sync/infrastructure/api_sync.dart:93-103` (`_failure`) i `account/infrastructure/api_account.dart:15-27`.
  - Evidence: `DioExceptionType.connectionTimeout || DioExceptionType.sendTimeout || DioExceptionType.receiveTimeout || DioExceptionType.connectionError => const RemoteOffline()` (api_products.dart:83-86).
  - Expected: jedna funkcja mapująca `DioException` na „brak sieci" i „błąd", używana przez wszystkie trzy adaptery; każdy adapter mapuje tylko na swój typ wyniku.
  - Why: nowy typ wyjątku trzeba dopisać w trzech miejscach, a jedno zostanie pominięte.

- [x] R4 Ta sama obsługa błędnego JSON w sześciu źródłach sync — apps/mobile/lib/products/infrastructure/drift_favorites_sync_source.dart:120 -> fix-review-1.md
  - Source: code-quality.md, DRY (wiedza o kształcie wiersza sync jest w kilku miejscach).
  - Issue: blok `try { wire = X.fromJson(json); } on FormatException { return null; } on TypeError { return null; }` powtarza się w `diary/.../drift_entries_sync_source.dart:107-115`, `diary/.../drift_meals_sync_source.dart:100-108`, `products/.../drift_favorites_sync_source.dart:120-128`, `products/.../drift_own_products_sync_source.dart:127-135`, `products/.../drift_recents_sync_source.dart:111-119`, `settings/.../drift_goals_sync_source.dart:104-111`, `sync/infrastructure/api_sync.dart:85-89` i `products/infrastructure/api_products.dart:37-44`. Dodatkowo `_snapshotOf` (zamiana `productSnapshot` na mapę JSON) jest identyczna w `drift_favorites_sync_source.dart:108-116` i `drift_recents_sync_source.dart:99-107`.
  - Evidence: `_snapshotOf` w obu plikach: `try { final data = jsonDecode(stored); if (data is Map<String, Object?>) return data; } on FormatException {} return const {};`.
  - Expected: jeden helper do dekodowania JSON kontraktu do wartości albo `null` i jeden helper do snapshotu; źródła go używają.
  - Why: każde nowe pole kontraktu wymaga dziś dotknięcia kilku bloków z tą samą obsługą.

- [x] R5 Dialog potwierdzenia napisany cztery razy — apps/mobile/lib/diary/presentation/copy_meal_screen.dart:55 -> fix-review-1.md
  - Source: code-quality.md, DRY („wyciągnij przy trzeciej kopii").
  - Issue: ten sam kształt `AlertDialog` z przyciskami Anuluj i potwierdź jest w `diary/presentation/copy_meal_screen.dart:55-80`, `diary/presentation/entry_form_screen.dart:329-344` (`_delete`), `products/presentation/product_form_screen.dart:278-293` (`_delete`) i `sync/presentation/unsent_changes_dialog.dart:12-28`.
  - Evidence: `showDialog<bool>(context: context, builder: (context) => AlertDialog(title: Text(...), actions: [TextButton(... pop(false) ... cancel), TextButton(... pop(true) ... )]))` (cztery miejsca).
  - Expected: jedna funkcja `confirmDialog(context, title, body?, confirmLabel, destructive)` w `ui/`, używana we wszystkich czterech miejscach.
  - Why: stylu i zachowania przycisku nie da się zmienić w jednym miejscu.

- [x] R6 Martwy kod: stałe bez wywołań — apps/mobile/lib/kernel/limits/limits.dart:34, apps/mobile/lib/ui/tokens.dart:117-118 -> fix-review-1.md
  - Source: code-quality.md, YAGNI („usuń kod bez wywołań").
  - Issue: `Limits.quantityDecimals` (limits.dart:34) nie ma żadnego odwołania. `AppRadii.iconButton` i `AppRadii.navBar` (tokens.dart:117-118) też nie są użyte w `lib/` ani w `test/`.
  - Evidence: `static const int quantityDecimals = 1;` (limits.dart:34); `static const double iconButton = 24;` i `static const double navBar = 32;` (tokens.dart:117-118).
  - Expected: te trzy stałe usunięte. Stałe `Limits.sync*` używane tylko przez test kontraktu zostają (AD6), to jest zamierzone.
  - Why: nieużywane tokeny sugerują, że coś zależy od wartości, której nic nie czyta.

- [x] R7 Nieaktualny opis ekranu Ustawienia — apps/mobile/lib/settings/presentation/settings_screen.dart:11 -> fix-review-1.md
  - Source: code-quality.md, Comments; nieaktualna dokumentacja po zmianie.
  - Issue: opis klasy mówi, że przypomnienia i usuwanie konta „arrive in M7" (nadejdą w M7). Oba są już w ekranie: `remindersSection` (linia 182) i `onDeleteAccount` (linia 204). Opis też wymienia „Language and theme (info only)", co zgadza się z kodem.
  - Evidence: `/// Board "Ustawienia" for M2: ... Reminders and Delete account arrive in M7.` (settings_screen.dart:11-12).
  - Expected: opis opisuje obecny stan ekranu, bez odwołania do milestone.
  - Why: nieaktualny opis wprowadza w błąd przy następnej zmianie.

- [x] R8 Formularz produktu z trzema trybami sterowanymi flagami — apps/mobile/lib/products/presentation/product_form_screen.dart:336 -> fix-review-1.md
  - Source: code-quality.md, Principles (SRP, „funkcja ma jeden powód do zmiany"); Simplification.
  - Issue: `ProductFormScreen` ma trzy tryby (`create`, `edit`, `entryValues`). Zachowanie zależy od trzech wyliczonych flag: `editing`, `valuesOnly` i `saving` (linie 336-339), plus `_saveAsProduct` i `switch` z `when !_saveAsProduct` (linie 172-182). Te flagi są sprawdzane w kilku miejscach `build` i `_submit`.
  - Evidence: `final editing = widget.mode == ProductFormMode.edit; final valuesOnly = widget.mode == ProductFormMode.entryValues; final saving = editing || _saveAsProduct;` (product_form_screen.dart:336-339).
  - Expected: reguły każdego trybu (czy zapisywać produkt, czy wymagać nazwy, jakie pola widać, co wysłać po zapisie) są w jednym miejscu, nie rozsypane po flagach. Zachowanie ekranu bez zmian.
  - Why: dodanie czwartego trybu albo zmiana reguły nazwy wymaga czytania całego widgetu.

### Nice to have
- R9 Test fake zegara i UUID zdublowane — apps/mobile/test/sync/application/fakes.dart:13 (not selected)
  - Source: code-quality.md, DRY (w testach).
  - Issue: `FixedClock` (test/sync/application/fakes.dart:13) robi to samo co `FakeClock` (test/support/fakes.dart:324). `_DescendingUuid` (test/diary/infrastructure/drift_entry_repository_test.dart:20) jest wariantem `FakeUuid` (test/support/fakes.dart:335).
  - Expected: jeden zegar i jeden UUID w `test/support/`, testy sync i diary go importują.

- R10 Komentarze odsyłają do historii przeglądów, których nie da się otworzyć — apps/mobile/lib/diary/application/copy_meal.dart:52 (not selected)
  - Source: code-quality.md, Comments („wyjaśnij dlaczego, cytuj id BR-/FR-/NFR-").
  - Issue: komentarze cytują identyfikatory z poprzednich przeglądów (R1–R11, Q3, Q4, Q6, Q12, „analysis Q6") i milestone'y (M2–M7, „task 06"). Te numery nie mówią nic bez starych plików review i zestarzeją się przy każdym przeglądzie.
  - Evidence: `copy_meal.dart:52` (R11), `:63` (R6); `sync/domain/sync_state.dart:28` (M6); `app/database.dart:34-36` (M2–M7); `diary/application/manage_meals.dart:36,126` (R10); `diary/application/entry_usage_recorder.dart:10,19,28` (Q3); `products/infrastructure/drift_favorites_recents.dart:197` (Q4); `app/router.dart:111` (Q12); `app/account_gone.dart:8` (analysis Q6).
  - Expected: komentarz podaje regułę i jej id z PRD (BR-, FR-, AD-) albo powód, nie numer przeglądu.

- R11 Komentarze powtórzone, zbyt długie i źle przypięte — apps/mobile/lib/app/providers.dart:315 (not selected)
  - Source: code-quality.md, Comments; user prosił o skrócenie komentarzy.
  - Issue: (a) gęstość komentarzy to ok. 9,5% linii (1450 z 15257 niepustych). Najgęściej: `products/application/product_ports.dart` (45 z 122 linii), `app/providers.dart` (42 z 420), `diary/presentation/entry_form_screen.dart` (36 z 610). (b) Te same zdania się powtarzają: „Every query filters by `user_id` (BR-001)" ok. 13 razy, „One instance serves one signed-in user" 11 razy, „Drift and SQLite errors never cross outward (AD5)" 7 razy. (c) `app/providers.dart:315-317`: dwa bloki dokumentacji pod jedną klasą `_SignedOutMeals` (jeden dotyczy „dostępu", drugi „no meals"). (d) `auth/infrastructure/supabase_auth_gateway.dart:13-15`: opis klasy `SupabaseAuthGateway` przypięty do stałej `reauthTimeout`, a klasa nie ma opisu. (e) Osiem linii komentarza ma ponad 120 znaków, np. `products/application/product_ports.dart:53`, `products/presentation/scan_screen.dart:17`.
  - Expected: komentarz zostaje tam, gdzie reguła jest nieoczywista; powtórzone zdania zostają raz (w opisie interfejsu albo pliku), a nie w każdej implementacji. Opisy są przypięte do właściwej klasy, a linie nie przekraczają 120 znaków.

- R12 Optymalizacja: wiersz z serwera parsowany kilka razy, a seed domyślnych posiłków liczony przy każdym odczycie — apps/mobile/lib/sync/application/apply_remote.dart:25 (not selected)
  - Source: code-quality.md, Principles (KISS/efficiency); bez wpływu na poprawność.
  - Issue: (a) `applyRows` woła `source.keyOf(row)`, które parsuje cały wiersz (apply_remote.dart:26), a potem `applyRemote`, które parsuje go drugi raz. `run_sync_cycle.dart:105-108` parsuje każdą wersję z odpowiedzi push przez `keyOf`, a `applyRows` (linie 119-123) parsuje je jeszcze raz. (b) `DriftMealRepository._seedDefaults` (drift_meal_repository.dart:46-51) wykonuje COUNT przy każdym `meals()` i na starcie każdego `watchMeals()`, choć po pierwszym zasianiu wynik się nie zmienia.
  - Evidence: `final key = source.keyOf(row);` (apply_remote.dart:26); `await _db.selectOnly(...)...addColumns([count])` w `_seedDefaults` (drift_meal_repository.dart:47-51).
  - Expected: wiersz parsowany raz na wejściu, wynik przekazany dalej; seed domyślnych posiłków sprawdzany raz na sesję albo przy zapisie.
  - Why: przy 500 wierszach w batchu to kilkukrotna praca bez zysku.

Verdict: changes requested (8 items)
