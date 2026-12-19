# Review: 11-mobile-global-review

## Round 1

Reviewed 2026-12-19 16:44 — scope: paths `apps/mobile` (lib, bez `lib/gen`, `*.drift.dart`, `l10n` generowanych) — workspace: main — checks: none

Założenie zadania: globalny audyt jakości warstwy mobile (bugi, architektura, jakość) względem `.ai-flow/docs/`. Reguły zależności (importy warstw i modułów, `sync` bez modułów funkcjonalnych, `app/` nieimportowane, pluginy tylko w `infrastructure`) sprawdzone skryptem na całym `lib/`: bez naruszeń.

### Important

- [x] R1 Otwarcie wpisu z cudzego udostępnionego produktu odpina go od produktu — `apps/mobile/lib/diary/presentation/entry_form_screen.dart:229` -> fix-review-1.md
  - Source: architecture.md AD21 (odpinanie tylko po zmianie lub usunięciu własnego produktu), FR-008, code-quality.md "Principle of least surprise"
  - Issue: Produkt udostępniony przez innego użytkownika ma `source = own` (API `ProductSource.own`, `isMine = false`), więc `snapshotOfProduct` zapisuje wpis z `EntrySource.own` i `sourceRef` = id cudzego produktu. Przy otwarciu takiego wpisu `_letGoOfMissingProduct` pyta `productExists`, który w routerze sprawdza tylko własne produkty użytkownika (`findOwn`), dostaje `false` i wywołuje `DetachProduct`. Samo obejrzenie wpisu zmienia więc wszystkie wpisy tego produktu na `manual`, podbija `updated_at`, ustawia `pending` i wysyła to do serwera. `own_product_filter.dart` wprost przewiduje, że klucze `own:` cudzych produktów nie są na urządzeniu.
  - Evidence: `productExists: (productId) async => await ref.read(localProductsProvider).findOwn(productId) != null,` (`app/router.dart:276`) oraz `await ref.read(detachProductProvider)(productId);` (`entry_form_screen.dart:239`)
  - Expected: Otwarcie wpisu nigdy nie zmienia danych wpisu zalogowanego z produktu udostępnionego przez innego użytkownika; odpięcie przy otwarciu dotyczy wyłącznie własnych produktów użytkownika, które zostały usunięte. Test pokrywa przypadek wpisu z cudzego produktu udostępnionego.
  - Why: Ciche zmiany danych zsynchronizowane na wszystkie urządzenia; wpis traci powiązanie ze źródłem (i np. trafianie do ostatnio używanych) bez żadnej akcji użytkownika.

- [x] R2 Błąd parsowania odpowiedzi API produktów wychodzi jako wyjątek i zawiesza skaner — `apps/mobile/lib/products/infrastructure/api_products.dart:36` -> fix-review-1.md
  - Source: architecture.md AD5 i "Cross-layer flow: Errors" ("No framework error crosses a layer outward"), code-quality.md "Boundaries" (odpowiedzi API są niezaufane)
  - Issue: `_guard` łapie tylko `DioException`. Wygenerowany klient Retrofit parsuje odpowiedź poza Dio i robi `rethrow` (`products_client.g.dart`: `ProductList.fromJson(_result.data!)`), więc odpowiedź 200 niezgodna z kontraktem (null w polu, inny typ, pusta treść) rzuca `TypeError`. `ApiSync` obsługuje ten przypadek (`on FormatException`, `on TypeError`), `ApiProducts` nie. Wyjątek przechodzi przez `LookupBarcode`/`SearchProducts` do UI: w `ScanScreen._onCode` `_lookingUp` zostaje `true` na zawsze (spinner, każdy kolejny kod ignorowany), w `AddProductScreen._search` to nieobsłużony błąd asynchroniczny bez komunikatu.
  - Evidence: `} on DioException catch (e) { return remoteFailure(e); }` (`api_products.dart:36`); `setState(() => _lookingUp = true); final result = await ref.read(lookupBarcodeProvider)(code);` (`scan_screen.dart:45`)
  - Expected: Każda nieudana lub niezgodna z kontraktem odpowiedź API produktów kończy się wartością `RemoteResult` (offline lub failed), nigdy wyjątkiem; skaner i wyszukiwarka zawsze wychodzą ze stanu ładowania. Test pokrywa odpowiedź niezgodną z kontraktem.
  - Why: Rozjazd wersji API i aplikacji albo jedna wadliwa pozycja wystarczy, żeby skanowanie przestało działać do ponownego otwarcia ekranu.

### Minor

- [x] R3 Wyszukiwanie zastępuje lokalny, niewysłany własny produkt starszą wersją z serwera — `apps/mobile/lib/products/application/search_products.dart:69` -> fix-review-1.md
  - Source: architecture.md "Local first" (AD4), app-flow.md §1 (Drift jest źródłem prawdy na urządzeniu)
  - Issue: Wyniki lokalne są podmieniane wersją z API o tym samym kluczu. Dla produktów z Open Food Facts i snapshotów ulubionych to zamierzone, ale dla własnego produktu użytkownika lokalny wiersz jest najnowszy, dopóki zmiana nie zostanie wysłana. Po edycji offline (albo gdy push się nie udał) wyszukiwanie online pokazuje stare wartości z serwera, a wybrany produkt trafia do wpisu ze starym snapshotem. To samo robi `LookupBarcode._merge`.
  - Evidence: `final listed = [for (final p in local) fresh[p.key] ?? p];` (`search_products.dart:69`, `lookup_barcode.dart:69`)
  - Expected: Własny produkt użytkownika w wynikach wyszukiwania i skanowania zawsze ma wartości z urządzenia; wersja z serwera uzupełnia tylko produkty, których urządzenie nie ma jako własnych. Test pokrywa produkt edytowany lokalnie i jeszcze niewysłany.
  - Why: Wpis może dostać nieaktualne kcal i makro bez wiedzy użytkownika.

- [x] R4 Lista wyników wyszukiwania nie ma limitu 30 — `apps/mobile/lib/products/application/search_products.dart:77` -> fix-review-1.md
  - Source: prd.md FR-006 ("return at most 30 results"), code-quality.md DRY (`Limits.searchResultLimit` istnieje)
  - Issue: Wynik łączy wszystkie lokalne dopasowania (ulubione, ostatnie, własne, bez limitu), do 30 z API i do 30 z cache, więc lista może mieć znacznie więcej niż 30 pozycji. `Limits.searchResultLimit` jest użyty tylko w zapytaniu do cache.
  - Evidence: `return SearchResults(products, onlineResultsMissing: false);` (oraz ścieżki w liniach 80 i 96 bez przycięcia)
  - Expected: Każdy `SearchResults` ma najwyżej `Limits.searchResultLimit` pozycji, z kolejnością z FR-006 (ulubione, ostatnie, własne, udostępnione, Open Food Facts). Test pokrywa przekroczenie limitu.
  - Why: Rozjazd z PRD i długa lista na słabych telefonach.

- [x] R5 Wyniki lokalne pojawiają się dopiero po odpowiedzi API, bez wskaźnika ładowania — `apps/mobile/lib/products/application/search_products.dart:55` -> fix-review-1.md
  - Source: app-flow.md §4 ("Search and barcode ask the API and the device at the same time. The device answers first"), prd.md BR-014
  - Issue: `SearchProducts` czeka najpierw na lokalne wyniki, potem na API, i zwraca jeden wynik dopiero na końcu. Przy słabej sieci użytkownik czeka do 10 s (timeout Dio), a ekran przez ten czas nie pokazuje ani wyników lokalnych, ani spinnera (`AddProductScreen` nie ma stanu ładowania). Dokument opisuje zachowanie, którego kod nie ma.
  - Evidence: `final local = await _local.search(query); return switch (await _api.search(query)) {` (`search_products.dart:55`); `final result = await ref.read(searchProductsProvider)(text);` (`add_product_screen.dart:78`)
  - Expected: Wyniki z urządzenia są widoczne bez czekania na API, a ekran pokazuje, że wyniki online jeszcze się ładują; app-flow.md §4 opisuje to, co robi kod.
  - Why: Offline-first wyszukiwarka sprawia wrażenie zawieszonej, gdy sieć jest wolna.

- [x] R6 Kopiowanie posiłku nie zachowuje kolejności wpisów — `apps/mobile/lib/diary/application/copy_meal.dart:62` -> fix-review-1.md
  - Source: code-quality.md "Principle of least surprise", komentarz w kodzie (zamierzona kolejność)
  - Issue: Kopie dostają czasy różniące się o 1 ms, żeby zachować kolejność źródła, ale Drift zapisuje `DateTime` z dokładnością do sekundy (`store_date_time_values_as_text: false`; `drift/lib/src/runtime/types/mapping.dart:72`: `millisecondsSinceEpoch ~/ 1000`). Wszystkie kopie mają więc ten sam `updated_at`, a dzień sortuje remis po losowym uuid `id`.
  - Evidence: `now: now.add(Duration(milliseconds: index)),`
  - Expected: Skopiowane wpisy pokazują się w dniu docelowym w tej samej kolejności co w źródle. Test na prawdziwym Drift (in-memory) to sprawdza.
  - Why: Skopiowany posiłek pokazuje produkty w losowej kolejności, wbrew intencji kodu.

- [x] R7 Błąd backfillu nie jest obsłużony i blokuje kolejne backfille — `apps/mobile/lib/sync/application/sync_engine.dart:199` -> fix-review-1.md
  - Source: code-quality.md "Errors" i "Cleanup", architecture.md AD5
  - Issue: Cykl jest opakowany w `on Object` ("must not leave the engine stuck"), a backfill nie: `.then` bez obsługi błędu. Wyjątek z magazynu (Drift) w `BackfillHistory` daje nieobsłużony błąd asynchroniczny, `_backfilling` nigdy nie wraca do `null`, więc `_startBackfill` już nie ruszy w tej sesji, i nie ma ponowienia.
  - Evidence: `_backfilling = _backfill(isCancelled: () => _disposed).then((outcome) { _backfilling = null; ...`
  - Expected: Błąd backfillu kończy się wynikiem `failed` z ponowieniem jak po nieudanym cyklu, a silnik może później zacząć backfill od nowa. Test silnika pokrywa backfill, który rzuca wyjątek.
  - Why: Historia na nowym urządzeniu może się przestać dociągać do restartu aplikacji.

- [x] R8 Odczyt-modyfikacja-zapis `SyncState` ściga się między backfillem a cyklem — `apps/mobile/lib/sync/application/backfill_history.dart:52` -> fix-review-1.md
  - Source: code-quality.md "State and side effects", architecture.md AD16
  - Issue: Backfill działa równolegle z cyklami push (silnik startuje go po udanym pełnym cyklu i zwalnia `_inFlight`). `BackfillHistory`, `RunSyncCycle.call` (`lastSyncAt`), `RunSyncCycle.push` (`failedCount`) i `PullPages` (`cursor`) zapisują cały wiersz `sync_state` po wcześniejszym `load()`, a tylko `PullPages` robi to w transakcji. Zapis z nieaktualnego odczytu cofa pola innego kroku: `cursor` (ponowny pull stron), `historyFrom`/`historyComplete` (powtórzony backfill), `lastSyncAt`, `failedCount`.
  - Evidence: `await _state.save((await _state.load()).copyWith(historyFrom: batch.from, historyComplete: !hasOlder));` (`backfill_history.dart:51`); `await _state.save((await _state.load()).copyWith(lastSyncAt: _clock.now()));` (`run_sync_cycle.dart:38`); `copyWith(failedCount: rejected)` (`run_sync_cycle.dart:65`)
  - Expected: Każda zmiana pola `SyncState` jest atomowa względem innych zmian tego wiersza, więc żaden krok nie cofa pola zapisanego przez inny. Test pokrywa backfill i push działające równolegle.
  - Why: Zbędny ruch sieciowy, cofnięty czas ostatniej synchronizacji i zgubiona liczba odrzuconych zmian w ustawieniach.

- [x] R9 `dayProvider` nie jest auto-dispose i trzyma aktywne zapytanie dla każdego odwiedzonego dnia — `apps/mobile/lib/diary/presentation/diary_providers.dart:152` -> fix-review-1.md
  - Source: code-quality.md "Cleanup: dispose controllers, streams and subscriptions"
  - Issue: `StreamProvider.family` bez `autoDispose` tworzy osobny strumień Drift dla każdej daty, którą użytkownik obejrzał (strzałki dnia, kalendarz, kopiowanie), i nigdy go nie zamyka. Każdy zapis do `diary_entries` uruchamia ponownie wszystkie te zapytania.
  - Evidence: `final dayProvider = StreamProvider.family<DiaryDay, LocalDate>((ref, date) {`
  - Expected: Strumień dnia żyje tylko, dopóki ekran go obserwuje; liczba aktywnych zapytań nie rośnie z liczbą przeglądanych dni.
  - Why: Rosnące zużycie pamięci i CPU przy każdym zapisie w dłuższej sesji.

- [x] R10 Usunięcie posiłku przenosi tylko wpisy obecne na urządzeniu — `apps/mobile/lib/diary/infrastructure/drift_meal_repository.dart:109` -> fix-review-1.md
  - Source: prd.md FR-018 ("moves its entries to the chosen meal"), architecture.md AD20
  - Issue: `delete` przenosi wpisy usuwanego posiłku tylko w lokalnej tabeli. Na urządzeniu z niepełną historią (nowy telefon: 7 dni + trwający backfill) starsze wpisy tego posiłku zostają na serwerze z id usuniętego posiłku. Po dociągnięciu pokazują się pod pierwszym posiłkiem listy, a nie pod tym, który użytkownik wybrał.
  - Evidence: `t.userId.equals(_userId) & t.meal.equals(meal.id) & t.deletedAt.isNull(),`
  - Expected: Wszystkie wpisy usuniętego posiłku, także te spoza lokalnej historii, trafiają do posiłku wybranego przez użytkownika, albo aplikacja jasno ogranicza usuwanie posiłku do pełnej historii. Rozwiązanie wybiera planning.
  - Why: Starsze dni po synchronizacji pokazują wpisy w innym posiłku, niż użytkownik wybrał.

- [x] R11 Ekran kopiowania liczy inne wpisy, niż kopiuje use case — `apps/mobile/lib/diary/presentation/copy_meal_screen.dart:114` -> fix-review-1.md
  - Source: architecture.md AD20 (wpis nieznanego posiłku pokazany pod pierwszym posiłkiem), prd.md FR-010
  - Issue: Ekran bierze liczbę i kcal z `entriesByMeal`, który przypisuje wpisy nieznanych posiłków do pierwszego posiłku (`resolveMeal`). `CopyMeal` kopiuje tylko wpisy o dokładnie tym samym `meal`. Dla pierwszego posiłku z takimi wpisami dialog potwierdza N wpisów i X kcal, a kopiuje mniej. Gdy wszystkie są „osierocone”, przycisk jest aktywny, a wynik to `CopyEmpty`.
  - Evidence: `final entries = day.value?.entriesByMeal[widget.meal] ?? const [];` vs `if (entry.meal == fromMeal) entry,` (`copy_meal.dart:50`)
  - Expected: Liczba i kcal w potwierdzeniu są równe temu, co kopiowanie faktycznie zapisze, a wpisy widoczne pod posiłkiem są kopiowane razem z nim.
  - Why: Użytkownik potwierdza coś innego, niż dostaje.

### Cosmetic

- R12 Zdublowany i przesunięty komentarz dokumentacji przy `_SignedOutMeals` — `apps/mobile/lib/app/providers.dart:296`
  - Source: code-quality.md "Comments"
  - Issue: Dwa komentarze `///` jeden pod drugim nad `_SignedOutMeals`; pierwszy pasuje do `_SignedOutEntries`, która zostaje bez komentarza.
  - Evidence: `/// Stands in while nobody is signed in, so a screen that is still on its way out never reads or writes` … `/// Stands in while nobody is signed in: no meals, nothing can be written.`
  - Expected: Każda klasa zastępcza ma jeden własny komentarz.
  - Why: Myląca dokumentacja. (not selected)

- R13 Komentarz klasy `SupabaseAuthGateway` jest przypięty do stałej `reauthTimeout` — `apps/mobile/lib/auth/infrastructure/supabase_auth_gateway.dart:13`
  - Source: code-quality.md "Comments"
  - Issue: `/// [AuthGateway] over Supabase Auth...` stoi nad komentarzem i deklaracją `reauthTimeout`, więc dartdoc przypisuje go stałej, a klasa nie ma opisu.
  - Evidence: `/// [AuthGateway] over Supabase Auth. It never logs emails, passwords or tokens.` / `const reauthTimeout = Duration(minutes: 3);`
  - Expected: Komentarz klasy stoi bezpośrednio nad klasą.
  - Why: Dokumentacja przypięta do złej deklaracji. (not selected)

Verdict: changes requested (11 items)
