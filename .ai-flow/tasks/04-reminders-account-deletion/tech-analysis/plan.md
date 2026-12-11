# M7 - przypomnienia i usuwanie konta

## Goal
Dodać mobilny moduł `reminders` (do 3 dziennych lokalnych powiadomień, godziny tylko na telefonie) oraz moduł `account` (mobile + API): usuwanie konta w aplikacji z ponownym uwierzytelnieniem, `DELETE /v1/account`, wykrywanie skasowanego konta na drugim telefonie. Spełnia FR-012, FR-016, BR-016, BR-017, BP-007.

## Approach
- **[decision]** Przypomnienia: `flutter_local_notifications` + `timezone` + `flutter_timezone`, codzienny `zonedSchedule` z `matchDateTimeComponents: time`, tryb inexact (bez uprawnienia exact-alarm); plugin tylko w `infrastructure` za portem `ReminderScheduler`. Godziny w nowej tabeli Drift `reminders` (user_id, id, minuty od północy), schema v4. Rejected: `shared_preferences`, odczyt z listy zaplanowanych powiadomień. (Q1)
- **[decision]** Re-auth: nowe metody portu `AuthGateway`; hasło = `signInWithPassword` na emailu bieżącego usera, sukces tylko przy tym samym user id; Google/Apple = ponowny OAuth i porównanie user id po powrocie deep linkiem. Inny user id -> „To nie jest Twoje konto”, wylogowanie, powrót do logowania (OAuth podmienia sesję, więc nie da się jej przywrócić). Rejected: re-auth zawsze hasłem, social poza M7. (Q2)
- **[decision]** `DELETE /v1/account`: transakcja kasuje wiersze usera (`products` po `owner_id`, `diary_entries`, `favorites`, `recents`, `user_settings`), potem Admin API GoTrue `DELETE {SUPABASE_URL}/auth/v1/admin/users/{id}` z `SUPABASE_SERVICE_ROLE_KEY` (tylko z env). Auth 404 i brak wierszy = sukces; błąd Auth -> 502 `ACCOUNT_DELETE_FAILED`, ponowienie dokańcza. Rejected: sam Admin API z kaskadą, kolejka retry. (Q3)
- **[decision]** Telefon B: sync na API sprawdza istnienie usera (`auth.users`) na początku push/pull/entries; brak -> 401 `ACCOUNT_DELETED` (nowy kod kontraktu). Klient mapuje na `SyncOutcome.accountDeleted`; `app/` czyści lokalne dane bez dialogu, anuluje przypomnienia, wylogowuje i pokazuje komunikat na logowaniu. Błąd odświeżenia sesji `user_not_found` traktowany tak samo. Rejected: tylko po stronie klienta, sprawdzanie w middleware każdego żądania. (Q4)
- **[fit]** Moduły `reminders` (mobile-only, AD2) i `account` (mobile + API) już są w tabeli modułów architecture.md; `account` nie importuje `auth` ani `sync` (AD3): deklaruje własne porty (`Reauthenticator`, `LocalDataCleaner`, `AccountApi`), adaptery w `app/`. Plugin powiadomień i ustawienia systemowe tylko przez porty/providery ustawiane w `app/` (AD9). (analysis.md: scope)
- **[fit]** Kontrakt najpierw: `apps/api/openapi.yaml` -> `make sync-contract` -> `make gen`; nowy `internal/account` w API z fasadą, domain/application/infrastructure/transport; `cmd/api` zostaje composition root (AD11). (analysis.md: scope)
- **[trade-off]** Godziny przypomnień poza sync, czyszczone przy wylogowaniu i usunięciu konta (`ClearReminders`: anuluj powiadomienia + usuń wiersze) - zgodnie z analizą, kosztem ponownej konfiguracji po zalogowaniu. (analysis.md: Q2, Q4)
- **[docs to update]** architecture.md: Stack (plugin powiadomień, Admin API GoTrue), Directory layout/Modules (konkrety `reminders`, `account`), nowa decyzja AD17 (reminders + account); prd.md UF-006 (M7 dostarczone); `.env.example`, README (nowe env). (Q1, Q3)

## Steps
1. [x] Kontrakt: w `apps/api/openapi.yaml` dodaj `DELETE /v1/account` (204, 401, 502), kody `ACCOUNT_DELETED`, `ACCOUNT_DELETE_FAILED`, opis 401 `ACCOUNT_DELETED` przy `/v1/sync/*`; `make sync-contract`, `make gen`, `make check-contract`.
2. [x] Config API: w `internal/platform/config/config.go` dodaj `SupabaseURL` (`SUPABASE_URL`) i `SupabaseServiceRoleKey` (`SUPABASE_SERVICE_ROLE_KEY`), obie wymagane, walidacja, błąd nie zdradza wartości; `config_test.go`; `.env.example`, `compose.yaml` (serwis `api`).
3. [x] Dev key: krok w Makefile/`cmd/devjwk` generujący lokalny service-role JWT (HS256, `role: service_role`, z `GOTRUE_JWT_SECRET`) do `.cache/`; sprawdź ręcznie, że lokalny GoTrue przyjmuje `DELETE /admin/users/{id}`.
4. [x] API `internal/account`: `account.go` (fasada, `New(pool, adminClient)`), `domain` (błędy `ErrAuthDeleteFailed`), `application/delete_account.go` (porty `UserData.DeleteAll`, `AuthAdmin.DeleteUser`; kolejność: wiersze, potem Auth, 404 = ok), `infrastructure` (repo SQL jedna transakcja, jawne kolumny; klient HTTP GoTrue z timeoutem, bez logowania klucza), `transport/handler.go` (204 / 502 `ACCOUNT_DELETE_FAILED`); podłącz w `cmd/api/main.go` i `server.go`.
5. [x] API sync: port `UserExists` w `sync/internal/domain`, sprawdzenie na początku push/pull/entries (`select exists(select 1 from auth.users where id = $1)` w `unit_of_work`/`querier`), błąd `ErrAccountGone` -> `transport` 401 `ACCOUNT_DELETED`; testy use case'ów (fake) i handlera.
6. [x] Testy API: use case `DeleteAccount` (fakes: kolejność, retry po błędzie Auth, brak danych), klient Admin API (`httptest`: 204, 404, 5xx, brak klucza w logach/błędach), repo na `testdb` (kasuje tylko dane usera, w tym produkty `own`; nie rusza OFF ani innych userów), handler (kody i błędy).
7. [x] Mobile deps i platformy: w `pubspec.yaml` dodaj `flutter_local_notifications`, `timezone`, `flutter_timezone`; Android: `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, receivery pluginu w `AndroidManifest.xml`, core library desugaring w `android/app/build.gradle.kts`; iOS: delegat `UNUserNotificationCenter` w `AppDelegate.swift`.
8. [x] `reminders` domain/application: `Reminder` (minuty od północy, 0-1439), reguła max 3 i brak duplikatu godziny, porty `ReminderStore`, `ReminderScheduler` (schedule, cancelAll, stan uprawnienia, prośba o zgodę), use case'y `AddReminder`, `RemoveReminder`, `WatchReminders`, `RescheduleReminders`, `ClearReminders`; publiczny `reminders.dart`.
9. [x] `reminders` infrastructure: tabela Drift `reminders` + `DriftReminderStore` (scope po user_id), `LocalNotificationsScheduler` (daily inexact, 3 stałe sloty id, tekst „Log your meals” / „Zapisz swoje posiłki” przekazany z zewnątrz).
10. [x] `app/database.dart`: dodaj tabelę, `schemaVersion` 4, `onUpgrade` `createTable`; `drift_schemas/drift_schema_v4.json`, wygenerowany `test/app/generated_migrations/schema_v4.dart`, `make gen-dart`.
11. [x] `reminders` presentation: sekcja „Przypomnienia” (lista godzin, dodaj przez `showTimePicker`, usuń, przycisk dodawania wyłączony przy 3 z komunikatem „Maximum 3 reminders.”, komunikat o braku zgody z przyciskiem do ustawień systemu, prośba o zgodę przy pierwszym dodaniu); provider `openSystemSettings` deklarowany w module, podpięty w `app/`; klucze ARB PL/EN.
12. [x] Auth: do `AuthGateway` dodaj `reauthMethod` (hasło / google / apple), `reauthenticate(Password)` i `reauthenticateWithProvider`, implementacja w `SupabaseAuthGateway` (porównanie user id, wynik `WrongAccount`); nowe `AuthFailure` `NotYourAccount`; mapowanie `user_not_found` przy odświeżeniu sesji na wylogowanie z oznaczeniem „konto usunięte”; provider `signInNoticeProvider` + komunikat na `LoginScreen`; ARB.
13. [x] `account` mobile: domain (wynik `DeleteAccountResult`: deleted, wrongPassword, wrongAccount, cancelled, offline, failed), application `DeleteAccount` (re-auth -> `AccountApi.delete` -> dopiero po sukcesie `LocalDataCleaner` + lokalne wylogowanie; przy błędzie dane zostają), infrastructure `ApiAccount` (generowany klient), presentation: dialog potwierdzenia (trwałe, nieodwracalne) -> pole hasła lub przycisk dostawcy -> postęp i błędy, ARB PL/EN; `account.dart`.
14. [x] Sync mobile: `SyncOutcome.accountDeleted`, `ApiSync` mapuje 401 z kodem `ACCOUNT_DELETED`, silnik zatrzymuje retry jak przy `unauthorized`; test `api_sync_test`, `sync_engine_test`.
15. [x] `app/` wiring: providery adapterów (`AccountApi`, `Reauthenticator` nad `AuthGateway`, `LocalDataCleaner` = `WipeUserData` + `ClearReminders`, `ReminderScheduler`, tekst przypomnienia z bieżącego locale); `RescheduleReminders` przy zmianie `currentUserId` i na `resumed` (obsługa zmiany strefy/locale); wylogowanie dodaje `ClearReminders`; reakcja na `accountDeleted` (wipe bez dialogu, clear, `signOut`, notice dla logowania); `SettingsScreen` dostaje `remindersSection` i `onDeleteAccount` (przycisk destrukcyjny, `Semantics`), router i `Routes`.
16. [x] Dokumentacja: zaktualizuj architecture.md, prd.md (UF-006), README / `.env.example` zgodnie z „docs to update”.

## Edge cases and risks
- Dodanie przypomnienia bez zgody na powiadomienia -> godzina zapisana, ekran pokazuje komunikat z przyciskiem do ustawień; po nadaniu zgody `RescheduleReminders` (start/resume) planuje bez ponownej konfiguracji (analysis.md: Q7)
- Usunięcie danych OK, Auth nie -> 502, dane na telefonie zostają, ponowienie dokańcza, brak danych = sukces (analysis.md: Q5, Q3)
- Re-auth anulowany lub złe hasło -> powrót do dialogu, nic nie usunięte; inne konto (social) -> „To nie jest Twoje konto”, wylogowanie (analysis.md: Q8, Q2)
- Konto usunięte na A, B z niewysłanymi zmianami -> 401 `ACCOUNT_DELETED`, wipe bez dialogu, komunikat na logowaniu (analysis.md: Q6, Q4)
- Zmiana strefy czasowej lub języka systemu -> przeplanowanie na `resumed`, tekst i strefa z bieżących ustawień (analysis.md: Q10)
- Ta sama godzina dodana drugi raz -> odrzucona regułą domeny (nieokreślone w analizie; unika dwóch powiadomień naraz)
- **[risk]** Klucz service-role w env API: nigdy w logach, repo ani odpowiedziach; produkcyjny sekret ustawia użytkownik przy wdrożeniu (M8). (Q3)
- **[risk]** Lokalny GoTrue może nie przyjąć wygenerowanego klucza admin - krok 3 weryfikuje ręcznie przed implementacją klienta. (Q3)
- **[risk]** Re-auth przez OAuth kończy się asynchronicznie deep linkiem i podmienia sesję; gateway czeka na zdarzenie `signedIn` z limitem czasu, anulowanie = `cancelled`. (Q2)
- **[risk]** System może opóźnić lub wyciszyć powiadomienia (oszczędzanie baterii, tryby skupienia) - zaakceptowane, bez gwarancji minuty. (analysis.md: Q10)

## Tests
- Domena i use case'y `reminders` (limit 3, duplikat, add/remove, `RescheduleReminders`, `ClearReminders`) z fake store i fake scheduler w `apps/mobile/test/reminders/` - covers steps 8, 15 (Q1)
- `DriftReminderStore` i migracja v4 w `test/reminders/infrastructure/` i `test/app/database_migration_test.dart` - covers steps 9, 10 (Q1)
- Widget test sekcji przypomnień (blokada 4. przypomnienia, komunikat o braku zgody) w `test/reminders/presentation/` - covers step 11
- `DeleteAccount` (kolejność, błędy, dane zostają po porażce) z fakes w `test/account/application/`; widget test dialogu usuwania w `test/account/presentation/` - covers step 13 (Q2, Q3)
- `SupabaseAuthGateway` re-auth (mapowanie, id mismatch) w `test/auth/` - covers step 12 (Q2)
- `ApiSync` mapowanie `ACCOUNT_DELETED`, silnik stopuje retry, reakcja w `app/` (`test/app/`) - covers steps 14, 15 (Q4)
- Go: use case, klient Admin API (`httptest`), repo na `testdb`, handler, config, sync `UserExists` - covers steps 2, 4, 5, 6 (Q3, Q4)
- For the `test` stage: faktyczne dostarczenie powiadomienia o zadanej godzinie na urządzeniu Android/iOS, zachowanie po restarcie telefonu, pełny przebieg usunięcia konta na lokalnym stacku (`make up`) z dwoma telefonami.

## Done when
- Kryteria FR-012 i FR-016 spełnione: powiadomienie o ustawionej godzinie, blokada 4. przypomnienia, po usunięciu konta logowanie tymi danymi nie działa a wszystkie wiersze usera i jego produkty znikają.
- `make lint`, `make test` czyste; `make check-contract` zielone.
- User action: ustawić `SUPABASE_URL` i `SUPABASE_SERVICE_ROLE_KEY` jako sekrety API przy wdrożeniu (M8); sprawdzić `POST_NOTIFICATIONS` i konfigurację iOS przy buildzie dystrybucyjnym.
