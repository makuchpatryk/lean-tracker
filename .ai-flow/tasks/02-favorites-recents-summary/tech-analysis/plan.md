    # M5: ulubione, ostatnie, kopiowanie posiłku, podsumowanie tygodnia

## Goal
Dodać w aplikacji mobilnej (lokalnie, bez sync) ulubione produkty i listę 20 ostatnich, zakładki Ulubione/Ostatnie w dodawaniu wpisu, kopiowanie jednego posiłku na dowolny dzień i posiłek z potwierdzeniem oraz zakładkę Podsumowanie z wykresem 7 dni (kcal, linia celu, średnia, średnie makro). Wszystko działa offline. Zmiany tylko w `apps/mobile`; API i kontrakt bez zmian.

## Approach
- **[decision]** Ulubione i ostatnie zostają w module `products` (tabele, codec snapshotu i wyszukiwanie już tam są, M4); nie powstaje moduł `favorites_recents`. Rejected: osobny moduł `favorites_recents` (przenoszenie tabel bez zysku). (Q1)
- **[deviation]** Ulubione i ostatnie w `products`, a nie w module `favorites_recents` z architecture.md (tabela modułów, AD2) - powód: M4 już położył tabele i wyszukiwanie w `products`. Architecture.md do poprawy (patrz `docs to update`). (Q1)
- **[decision]** `diary` deklaruje port `EntryUsageRecorder` (jak `EntryProductCreator`). `AddEntry` i `EditEntry` wołają go po udanym zapisie wpisu, z pominięciem źródła `manual`. `app/` podłącza adapter, który zamienia `ProductSnapshot` na produkt i woła use case `RecordRecent` z `products`. Rejected: wywołanie z presentation (reguła w widgecie); wyprowadzanie ostatnich z tabeli wpisów (kopie by się liczyły, a tabela recents jest pod sync M6). (Q2)
- **[decision]** Błąd zapisu do ostatnich jest best effort: port zwraca wartość, nie wyjątek; wpis zostaje zapisany, błąd nie jest pokazywany użytkownikowi. Rejected: wspólna transakcja wpisu i recents (sprzęga adaptery dwóch modułów); komunikat dla użytkownika. (Q3)
- **[decision]** Limit 20 ostatnich trzymany przy zapisie: w jednej transakcji Drift upsert wiersza (`user_id`, `product_key`, `last_used_at` = now, ostatnia ilość i jednostka, snapshot), a potem usunięcie wierszy użytkownika poza 20 najnowszymi. Stała `recentsLimit = 20` w `products/domain` (nie w `kernel/limits`, bo nie jest wartością kontraktu). Sortowanie: `last_used_at` malejąco, przy remisie `product_key` rosnąco. Rejected: limit przy odczycie (tabela rośnie bez końca). (Q4)
- **[decision]** Odznaczenie ulubionego = soft delete (`deleted_at` i `updated_at` = now), ponowne oznaczenie = nowy wiersz z nowym uuid i aktualnym snapshotem; zgodne z D-68 i gotowe pod tombstone w M6. Rejected: ożywianie wiersza (odbiega od D-68); twarde usunięcie (brak tombstone do sync). (Q5)
- **[decision]** Kopiowanie posiłku = nowy use case `CopyMeal` w `diary/application`. Dla każdego wpisu źródłowego (live, ten dzień i posiłek) tworzy nowy `DiaryEntry` (nowe id przez `Uuid`, `updatedAt` = now, ten sam snapshot, ilość i jednostka, nowa data i posiłek). Nie woła recordera (kopiowanie nie zmienia ostatnich). Rejected: kopiowanie przez `AddEntry` (parsowanie tekstu ilości); metoda `copyMeal` w repozytorium (reguła w adapterze). (Q6)
- **[decision]** Zapis kopii w jednej transakcji: nowa metoda `EntryRepository.saveAll(List<DiaryEntry>)`, żeby nie zostać z połową kopii po błędzie. Brak dodatkowych sprawdzeń poza potwierdzeniem w UI; duplikaty w tym samym posiłku i dniu są dozwolone. (Q6, Q7)
- **[decision]** Wykres tygodnia rysowany `CustomPaint`/`CustomPainter` w `summary/presentation`, bez nowej zależności (nie ma `fl_chart`). Rejected: `fl_chart` (nowa zależność bez potrzeby przy 7 słupkach). (Q8)
- **[decision]** Podsumowanie tygodnia to nowy moduł `summary` (mobile-only, AD2): `domain` (agregacja 7 dni), `application` (use case `WatchWeekSummary` z portem `WeekEntries`), `presentation` (ekran i wykres). Adapter na `EntryRepository` i mapowanie celów żyją w `app/`. Moduł deklaruje własne typy dnia i celów (AD3), nie importuje `diary`. (Q9)
- **[decision]** Dane tygodnia z jednego zapytania: `EntryRepository.watchRange(LocalDate from, LocalDate to)` (strumień; `user_id`, zakres `entry_date`, `deleted_at` null). Istniejący indeks `diary_entries_user_date_idx (user_id, entry_date)` obsługuje zapytanie, więc migracja nie jest potrzebna. Rejected: 7 × `watchDay` (więcej subskrypcji, sklejanie w application). (Q10)
- **[decision]** Zakres podsumowania: dziś i 6 dni wstecz, liczone od zegara (`Clock`) i lokalnej daty urządzenia (BR-004), niezależnie od daty wybranej w Dzienniku. (Q11)
- **[decision]** Odświeżanie po kopiowaniu: wystarcza strumień `watchDay` (już żywy); po potwierdzeniu ekran wraca do szczegółów posiłku źródłowego albo do Dziennika. Bez ręcznego unieważniania providera. (Q12)
- **[decision]** Podsumowanie: średnia kcal i średnie makro liczone po dniach, które mają co najmniej jeden żywy wpis (BR-015); dni puste to 0 słupków, ale nie wchodzą do średniej. Średnia kcal opisana etykietą `Średnia (dni z wpisami)`, zgodnie z makietą. (analysis.md: Q10, BR-015)
- **[decision]** Zakładka Ulubione/Ostatnie w ekranie dodawania wpisu (tabs Search, Favorites, Recents z UF-003); wybór ulubionego lub ostatniego otwiera formularz ilości z zapamiętaną ilością i jednostką (BP-003). Gwiazdka na liście produktów i w formularzu ilości. (analysis.md: Q2)
- **[trade-off]** Ulubione i ostatnie działają lokalnie kosztem braku danych na drugim urządzeniu do M6. (analysis.md: Q5)
- **[trade-off]** Ulubione i ostatnie zachowują wersję produktu z chwili użycia (snapshot), kosztem braku poprawek z bazy. (analysis.md: Q12)
- **[fit]** Warstwy zgodne z architecture.md: reguły w `domain`/`application`, Drift tylko w `infrastructure`, widgety bez SQL, wiring w `app/` (AD9, AD12). Nowe zapytania na istniejących tabelach typowane (bez `SELECT *`).
- **[docs to update]** `.ai-flow/docs/architecture.md`: tabela modułów (`favorites_recents` nie powstaje, ulubione i ostatnie są w `products`; `summary` używany przez mobile), sekcja Modules w katalogu. (Q1, Q9)
- **[docs to update]** `.ai-flow/docs/architecture.md` AD-lista: nowe decyzje (port `EntryUsageRecorder`, `saveAll`, `watchRange`) albo tylko wpis o `summary`. (Q2, Q9)

## Steps
1. [x] `products/domain/`: dodać `recentsLimit = 20` i metodę tworzącą klucz z `Product` (już jest `key`, bez zmian); sprawdzić `product_snapshot_codec.dart` pod zapis ostatnich (bez zmian w formacie).
2. [x] `products/application/product_ports.dart`: porty `FavoritesStore` (`watchFavorites()`, `isFavorite(key)`/`watchIsFavorite(key)`, `toggle(Product)`) i `RecentsStore` (`watchRecents()`, `record(Product, quantity, unit, now)` zwracające `RecentSaved`/`RecentNotSaved`).
3. [x] `products/application/toggle_favorite.dart` i `record_recent.dart` (use cases; `RecordRecent` przycina do `recentsLimit`, wywołuje port, nie rzuca wyjątku). Czas i id przez `Clock`/`Uuid` (wstrzykiwane).
4. [x] `products/infrastructure/drift_favorites_recents.dart`: implementacje portów nad `$FavoriteProductsTable`/`$RecentProductsTable`; `toggle` = odczyt żywego wiersza + soft delete lub insert z nowym uuid, w jednej transakcji; `record` = upsert + przycinanie do 20 w jednej transakcji (Q4); filtr `user_id` wszędzie (BR-001); dekodowanie przez `decodeSnapshot`, niepoprawne wiersze pomijane.
5. [x] `products/products.dart`: eksport nowych portów, use cases i adapteru (publiczny plik modułu).
6. [x] `diary/application/entry_usage_recorder.dart`: port `EntryUsageRecorder { Future<void> record(ProductSnapshot snapshot, double quantity, EntryUnit unit); }` (własny typ, bez importu `products`).
7. [x] `diary/application/add_entry.dart` i `edit_entry.dart`: nowy parametr konstruktora (recorder), wywołanie po `Saved` dla `source != manual`; błąd recordera nie zmienia wyniku (Q3). Aktualizacja `addEntryProvider`/`editEntryProvider` w `diary_providers.dart`.
8. [x] `app/product_adapters.dart` (lub nowy `app/usage_recorder.dart`): adapter `ProductsUsageRecorder implements EntryUsageRecorder` - `ProductSnapshot` → `Product` (own: id = `sourceRef`; off: barcode = `sourceRef`), klucz `own:`/`off:`, wywołanie `RecordRecent`. Wiring w `app/providers.dart` (`appOverrides`) i zależność `addEntry`/`editEntry`.
9. [x] `diary/infrastructure/drift_entry_repository.dart`: `watchRange(from, to)` (zakres po `entryDate` ISO text, `deleted_at` null, `user_id`) i `saveAll(entries)` w jednej transakcji (Q6). Aktualizacja `diary/application/entry_repository.dart` (interfejs) i atrap: `app/providers.dart` (`_SignedOutEntries`), `test/support/fakes.dart`.
10. [x] `diary/domain/diary_entry.dart`: `copyTo({id, date, meal, now})` - nowy wpis z tym samym snapshotem, ilością i jednostką (BR-007).
11. [x] `diary/application/copy_meal.dart`: use case `CopyMeal(repository, clock, uuid)`: odczyt żywych wpisów (date, meal) przez `watchRange(d,d)` lub osobną metodę, `copyTo` dla każdego, `saveAll`; wynik `CopyDone(count, kcal)` / `CopyNotSaved` / `CopyEmpty`. Nie woła recordera.
12. [x] `diary/presentation/meal_details_screen.dart`: przycisk "Kopiuj" (wyłączony, gdy posiłek pusty - BP-004), prowadzi do ekranu kopiowania.
13. [x] `diary/presentation/copy_meal_screen.dart`: wybór daty docelowej (date picker jak w formularzu), posiłku docelowego (cztery opcje), przycisk "Kopiuj N wpisów" z potwierdzeniem (dialog z liczbą wpisów i kcal) przed wywołaniem `CopyMeal`; po sukcesie powrót (Q12); w trakcie zapisu przycisk wyłączony.
14. [x] `products/presentation/` zakładki w `add_product_screen.dart`: Search / Favorites / Recents (`TabBar`), listy z `product_tile.dart`; gwiazdka w `ProductTile` (osobny przycisk, nie zmienia wyboru produktu); pusta lista → "No favorites yet" / "No recent products" (ARB).
15. [x] `diary/presentation/entry_form_screen.dart`: gwiazdka przy nazwie produktu (ukryta dla `manual`, bo brak klucza); ilość i jednostka z ostatnich przy wyborze z Recents (BP-003); parametry trasy `quantity` rozszerzone o zapamiętaną ilość i jednostkę (`app/router.dart`, typ `extra` z walidacją: niepoprawna jednostka → `unitsFor(product).first`).
16. [x] `lib/summary/domain/`: `WeekSummary` (7 dni: data, kcal, białko, tłuszcz, węgle; `average` kcal i makro po dniach z wpisami; `null` gdy brak wpisów → "—"); typy `DaySummary` i `WeekGoals` własne (AD3).
17. [x] `lib/summary/application/week_summary.dart`: port `WeekEntries` (`Stream<List<DaySummaryInput>>` dla zakresu) i use case `WatchWeekSummary(port, clock, goals)`: zakres `today-6..today` (Q11), strumień.
18. [x] `app/product_adapters.dart` / `app/summary_adapters.dart`: adapter `WeekEntries` nad `EntryRepository.watchRange` (DiaryEntry → typy summary), dostawca celów z `dailyGoalsProvider` mapowany na `WeekGoals`; wiring w `app/providers.dart`.
19. [x] `lib/summary/presentation/week_chart.dart` (`CustomPainter`: 7 słupków, brązowe nad celem, linia przerywana celu, puste dni = zero, skala min 1 kcal) i `summary_screen.dart` (średnia kcal, średnie makro obok celu makro, stan "—" bez wpisów, `Semantics` na wykresie).
20. [x] `app/router.dart` i `app/shell_scaffold.dart`: trzecia zakładka Podsumowanie (`StatefulShellBranch`, `Routes.summary` w `route_guard.dart`); trasa kopiowania `meal/:meal/copy`.
21. [x] ARB: klucze EN i PL dla zakładek, gwiazdki, pustych stanów, kopiowania, potwierdzenia, podsumowania i błędu kopiowania (bez tekstu w widgetach); regeneracja `make gen-dart` (lokalizacje są commitowane).
22. [x] `docs/` - patrz "docs to update" w Approach.

## Edge cases and risks
- Wpis bez produktu (`manual`) → nie trafia do Ostatnich i nie ma gwiazdki (Q4 analysis) → recorder pomija `manual`; gwiazdka ukryta.
- Zapis wpisu udany, zapis do ostatnich się nie udał → wpis zostaje, błąd połknięty, brak komunikatu (Q3).
- Błąd podczas kopiowania → `saveAll` w transakcji: nic nie zapisane, komunikat "nie udało się skopiować" (nowy klucz ARB), źródło bez zmian.
- Kopiowanie do tego samego posiłku i dnia → duplikaty, bez blokady (Q7); potwierdzenie pokazuje liczbę i kcal.
- Podwójne stuknięcie gwiazdki → przycisk wyłączony w trakcie operacji; `toggle` czyta i pisze w jednej transakcji, więc nie powstają dwa żywe wiersze dla jednego klucza.
- Przycinanie ostatnich przy remisie `last_used_at` → deterministyczne sortowanie po `product_key` (Q4).
- Ostatnie/ulubione z produktem poprawionym lub usuniętym w bazie → snapshot z chwili użycia (Q12 analysis); wpisy nie znikają.
- Niepoprawny wiersz w `favorites`/`recents` (snapshot nie parsuje) → pomijany przez `decodeSnapshot`, bez wyjątku.
- Zapamiętana jednostka niepasująca do produktu (np. `serving` bez porcji) → formularz wraca do domyślnej jednostki (`unitsFor(product).first`).
- Podsumowanie bez wpisów → 0 słupków, średnia "—" (UF-005). Średnia tylko z dni z wpisami (BR-015).
- Zmiana użytkownika (wylogowanie) → nowe providery czytają `currentUserId` jak istniejące (BR-001); dane innego użytkownika niewidoczne.
- Zakres dat i strefa: granice liczone z `LocalDate` (bez instantów), zapytanie po tekście ISO (BR-004).
- Wydajność: `watchRange` na 7 dni i transakcja ostatnich to małe zapytania; NFR-002 (zapis ≤300 ms p95) sprawdzić w `test` stage.
- **[risk]** Tabela `recents` w schemacie v2 nie ma `updated_at` (PRD §13 go przewiduje) - M6 (sync) będzie wymagał migracji v3. Mitigacja: zapisać w planie M6; M5 nie zmienia schematu.
- **[risk]** Best effort ostatnich może pominąć aktualizację (Q3) - akceptowane; mitigacja: kolejne użycie produktu naprawia listę.
- **[risk]** Makieta (design.html, Podsumowanie) pokazuje linię "Masz wpisy z N z 7 dni" i "Brązowe słupki przekraczają cel" - pierwsza nie jest w analysis.md, więc nie jest implementowana; druga (kolor słupków nad celem) jest w zakresie.

## Tests
- `diary/domain/diary_entry` - `copyTo` daje nowe id, tę samą snapshot, ilość, jednostkę, nową datę i posiłek (`test/diary/domain/diary_entry_test.dart`) - krok 10.
- `diary/application/copy_meal` - kopiuje wszystkie żywe wpisy posiłku, źródła zostają, pusty posiłek → `CopyEmpty`, błąd → `CopyNotSaved`, nie woła recordera (`test/diary/application/copy_meal_test.dart`) - krok 11.
- `diary/application/add_entry`, `edit_entry` - recorder wołany po `Saved`, nie dla `manual`, błąd recordera nie zmienia wyniku (`test/diary/application/*_test.dart`) - krok 7.
- `products/application/record_recent` - przycinanie do 20, najnowszy pierwszy, remis po kluczu, błąd portu → `RecentNotSaved` bez wyjątku (`test/products/application/record_recent_test.dart`) - kroki 2-3.
- `products/application/toggle_favorite` - dodanie, odznaczenie, ponowne oznaczenie (`test/products/application/toggle_favorite_test.dart`).
- `products/infrastructure/drift_favorites_recents` - soft delete i nowy wiersz przy ponownym oznaczeniu; przycinanie w transakcji; izolacja użytkowników; pominięcie niepoprawnego snapshotu (`test/products/infrastructure/drift_favorites_recents_test.dart`) - kroki 4.
- `diary/infrastructure/drift_entry_repository` - `watchRange` (granice dat, usunięte wpisy, inny użytkownik), `saveAll` atomowe przy błędzie (`test/diary/infrastructure/drift_entry_repository_test.dart`) - krok 9.
- `summary/domain` - średnia tylko z dni z wpisami, zera dla pustych dni, "—" bez wpisów, średnie makro (`test/summary/domain/week_summary_test.dart`) - krok 16.
- `summary/application` - zakres `today-6..today` z fałszywego zegara, nie zależy od wybranej daty (`test/summary/application/watch_week_summary_test.dart`) - krok 17.
- Widget (tag `widget`): zakładki i gwiazdka w `add_product_screen_test.dart`; gwiazdka i prefill w `entry_form_screen_test.dart`; przycisk Kopiuj i potwierdzenie w `meal_details_screen_test.dart` i `copy_meal_screen_test.dart`; ekran podsumowania (obecność słupków i etykiety średniej, bez pikseli) w `test/summary/presentation/summary_screen_test.dart` - kroki 12-15, 19.
- Istniejące testy (`database_migration_test`, `limits_contract_test`) bez zmian; migracja nie jest potrzebna.
- For the `test` stage: NFR-002 (zapis wpisu ≤300 ms p95) i ręczna weryfikacja wykresu na urządzeniu; integration tests nie są pisane (code-quality).

## Done when
- FR-009, FR-010, FR-011, BP-003, BP-004, UF-005 spełnione: 20 ostatnich, ulubione bez limitu, kopiowanie posiłku z potwierdzeniem, wykres 7 dni z linią celu i średnią.
- `make test-fast` (jednostkowe) i `make test` (widget) zielone; `make lint` czysty.
- `make gen-dart` wykonane po zmianie ARB; wygenerowane lokalizacje zacommitowane razem z kodem (w commit-pr).
- `architecture.md` zaktualizowany (sekcja "docs to update").
- Brak akcji użytkownika: zmiana lokalna, bez deploya i kontraktu API.
