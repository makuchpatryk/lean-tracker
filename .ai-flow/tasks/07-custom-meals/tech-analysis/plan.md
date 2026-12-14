# Własne posiłki: 5 domyślnych, edytowalna lista

## Goal
Dziennik startuje z 5 posiłkami (Śniadanie, II śniadanie, Obiad, Podwieczorek, Kolacja). W ustawieniach można dodać własny posiłek, zmienić nazwę, zmienić kolejność i usunąć posiłek (wpisy przenoszone do wybranego innego). Lista jest synchronizowana z kontem. To odwraca BR-005 ("stałe kategorie, bez własnych").

## Decyzje użytkownika
- 5 domyślnych w tej kolejności: Śniadanie, II śniadanie, Obiad, Podwieczorek, Kolacja.
- Edycja: dodawanie, zmiana nazwy (także domyślnych), zmiana kolejności, usuwanie (także domyślnych).
- Usuwanie: pytanie, dokąd przenieść wpisy; nic nie ginie.
- Lista synchronizowana z kontem (API, baza serwera, protokół sync).

## Approach
- **[decision]** Posiłek ma stabilny `id` (tekst). Domyślne mają stałe id `breakfast`, `second_breakfast`, `lunch`, `snack`, `dinner` (stare wpisy mają już `breakfast/lunch/dinner/snack`, więc migracja danych nie jest potrzebna; nowe jest tylko `second_breakfast`). Własne mają id = uuid. Wpisy trzymają `meal` = id posiłku, kolumna zostaje tekstem. Rejected: id liczbowe / pozycja jako klucz (zmiana kolejności psułaby wpisy).
- **[decision]** Kolejność i nazwy: tabela `meals(id, name nullable, position, updated_at, deleted_at)`. `name = null` dla domyślnego znaczy "nazwa z tłumaczeń" (PL/EN), ustawiona nazwa wygrywa. Rejected: zapisywanie przetłumaczonej nazwy domyślnych (zmiana języka nie zmieniałaby nazw).
- **[decision]** Pierwsze uruchomienie: brak wierszy = aplikacja zapisuje 5 domyślnych z deterministycznymi id, więc dwa telefony tego samego konta łączą się przez LWW bez duplikatów.
- **[decision]** Usuwanie = tombstone (`deleted_at`) w jednej transakcji z przeniesieniem wpisów do wskazanego posiłku (każdy przeniesiony wpis dostaje nowe `updated_at`, więc idzie w sync). Nie da się usunąć ostatniego posiłku.
- **[decision]** Synchronizacja jako nowa kolekcja `meals` obok `entries`, `favorites`, `recents`, `settings` (ta sama zasada LWW). Serwer: tabela `public.meals`, `server_seq`, bez klucza obcego z `diary_entries.meal` (wpis z nieznanym id jest dopuszczalny).
- **[decision]** Wpis z nieznanym lub skasowanym id posiłku (wyścig między telefonami) pokazuje się w pierwszym posiłku listy; dane nie są zmieniane.
- **[decision]** Limity: 1 do 10 posiłków, nazwa 1 do 40 znaków po przycięciu.
- **[trade-off]** Dużo plików: `Meal` przestaje być enumem. W zamian jedna lista i jedno źródło prawdy, bez specjalnych przypadków dla domyślnych.
- **[docs to update]** `prd.md` (BR-005, "Custom meal categories" z poza zakresu, FR-003, FR-004, FR-010, model danych `meal`, UF z "czterema sekcjami posiłków", nowy FR i UF dla ustawień posiłków), `app-flow.md`, `architecture.md` (kolekcja sync `meals`).

## Steps
1. [x] Serwer, baza: migracja `0008_meals.sql` (`public.meals(user_id, id, name, position, updated_at, deleted_at, server_seq)`, pk `(user_id, id)`, RLS i guarded revoke jak w `0003`, indeks `(user_id, server_seq)`); zdjęcie `check (meal in (...))` z `diary_entries.meal` i zastąpienie go `length(meal) between 1 and 64`.
2. [x] Serwer, sync: `openapi.yaml` (`SyncMeal`, kolekcja `meals` w push i pull, `SyncEntry.meal` jako string do 64 znaków), `make gen` i `make sync-contract`; moduł `sync` obsługuje `meals` (store, LWW, kursor); walidacja wpisu zamiast enum sprawdza długość. Testy DB i jednostkowe.
3. [x] Mobile, dane: drift schema v5 (tabela `meals`, migracja z v4 wstawia 5 domyślnych wierszy, `drift_schemas/drift_schema_v5.json`, test migracji); `MealsRepository` + `drift_meals_sync_source.dart`; podłączenie kolekcji `meals` do sync (push, pull, stan oczekujących); klient wygenerowany z OpenAPI.
4. [x] Mobile, domena: `Meal` jako klasa (`id`, `name?`, `position`), `MealList` z regułami (1 do 10, nazwa 1 do 40, nie usuwaj ostatniego); use case'y `AddMeal`, `RenameMeal`, `ReorderMeals`, `DeleteMeal(moveEntriesTo)` (transakcja z przeniesieniem wpisów), `SeedDefaultMeals`.
5. [x] Mobile, dziennik: `watch_day`, `day_totals`, `copy_meal`, `add_entry`, `edit_entry`, repozytorium i sync wpisów używają id posiłku; `DiaryScreen` rysuje N kart z listy; kolory akcentów z palety po pozycji (cyklicznie); trasy przekazują id posiłku; `DiaryFormat.mealName` bierze nazwę własną albo tłumaczenie domyślnej.
6. [x] Mobile, ustawienia: ekran "Posiłki" w Ustawieniach (lista z przeciąganiem kolejności, zmiana nazwy, dodawanie, usuwanie z wyborem posiłku docelowego); teksty PL i EN.
7. [x] Testy: reguły `MealList`, use case'y, migracja drift v4 do v5, sync `meals` (mobile i Go), ekran posiłków, dziennik z 5 i z własnymi posiłkami.
8. [x] Docs z listy `[docs to update]`.

## Edge cases and risks
- Dwa telefony tworzą domyślne jednocześnie -> te same id, LWW, brak duplikatów.
- Posiłek usunięty na telefonie A, na B jeszcze trwa dodawanie wpisu do niego -> wpis z nieznanym id trafia do pierwszego posiłku w widoku (dane bez zmian).
- Zmiana nazwy domyślnego, potem zmiana języka -> nazwa własna zostaje.
- Stare wpisy (`lunch` = Obiad, `dinner` = Kolacja, `snack` = Podwieczorek) zmieniają wyświetlaną nazwę ("Lunch" na "Obiad", "Dinner" na "Kolacja", "Snack" na "Podwieczorek"); id bez zmian.
- Reguła BR-005 w PRD jest odwrócona świadomie (decyzja użytkownika).
- Zakres: ok. 40 plików w mobile i API; zalecany podział na 2 PR-y (serwer + sync, potem mobile).
