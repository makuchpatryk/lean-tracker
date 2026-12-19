# Fix: 12-global-review
Source: review/review.md R1 R2 R3 R4 R5

## Goal
Re-autentykacja Google/Apple przed usunięciem konta przechodzi tylko na nowym logowaniu, błędy strumienia auth są obsłużone, pół-usunięte konto kończy się samo przy następnym kontakcie z API, `make lint` formatuje cały ręczny kod Dart, a deploy.md opisuje stan obecny.

## Approach
- **[decision]** Re-auth OAuth przyjmuje `signedIn` tylko wtedy, gdy `session.user.lastSignInAt` (czas serwera) jest późniejszy niż `currentUser.lastSignInAt` zapamiętany przed otwarciem przeglądarki. Odtworzone stare zdarzenia z `ReplaySubject` gotrue mają czas nie późniejszy i są pomijane. Rejected: porównanie z zegarem telefonu (wrażliwe na przesunięcie zegara), własny strumień zdarzeń, porównanie tokenów sesji. (Q1, Q2)
- **[decision]** Subskrypcja `onAuthStateChange` w konstruktorze dostaje `onError`, który połyka błąd bez zmiany `AuthStatus`. Re-auth pomija błędy strumienia i czeka na pasujące `signedIn` albo timeout. (Q2)
- **[decision]** Nowy use case `FinishAccountDeletion` w `account/application` (port `AccountApi`). `AccountGone` (`app/`) przy `ACCOUNT_DELETED` najpierw raz woła go best effort (wynik ignorowany), potem wipe i signOut. `DELETE /v1/account` jest otwarte dla usuniętego konta i idempotentne: konto usunięte w całości gdzie indziej daje 204 bez skutków, a nieudana próba ponowi się przy następnym zalogowaniu. Rejected: dialog dla użytkownika, ponawianie po stronie serwera. (Q3)
- **[fit]** `account` nie importuje `auth`/`sync`. `app/` podłącza `ApiAccount` przez provider modułu (AD3, AD9). Błędy jako wartości (AD5): `ServerDeleteOutcome`, bez wyjątków. (Q3)
- **[decision]** `lint-dart` formatuje pliki z `find lib test -name '*.dart'` z wykluczeniem kodu generowanego (`lib/gen/`, `*.drift.dart`, `lib/l10n/app_localizations*.dart`, `test/app/generated_migrations/`), więc nowy moduł wchodzi do sprawdzania sam. Rejected: dopisanie dwóch katalogów do jawnej listy. (Q4)
- **[docs update]** `app-flow.md` §8, wiersz 401 `ACCOUNT_DELETED`: telefon najpierw ponawia `DELETE /v1/account` (dokończenie pół-usuniętego konta), potem wipe i sign-out. (Q3)
- **[docs update]** `deploy.md` "Owner setup → 1. App identifier" oraz linia o jobach mobilnych, a także komentarz w `scripts/app-id.sh`: stan obecny (R5).

## Steps
1. [x] `apps/mobile/lib/auth/infrastructure/supabase_auth_gateway.dart`: w konstruktorze `listen(_onAuthState, onError: (_) {})` z komentarzem dlaczego (gotrue wysyła błędy odświeżania jako błędy strumienia). (R3)
2. [x] Ten sam plik, `reauthenticateWithProvider`: przed `signInWithOAuth` zapamiętać `DateTime.tryParse(user.lastSignInAt ?? '')`. Czekać na pierwsze `signedIn`, którego `session.user.lastSignInAt` parsuje się na czas późniejszy od zapamiętanego, a błędy strumienia pomijać (np. `handleError` przed `firstWhere`). Brak zapamiętanego czasu daje `SocialSignInFailed` bez otwierania przeglądarki. Logikę porównania wydzielić do czystej funkcji (np. `isFreshSignIn(before, after)`), żeby dało się ją testować bez SDK. (R1)
3. [x] Testy w `apps/mobile/test/auth/infrastructure/`: (a) czysta funkcja: późniejszy czas = świeże, równy/wcześniejszy/null = nie; (b) gateway z fałszywym `GoTrueClient` (stream z historią: stare `signedIn` tego samego usera, błąd, potem nowe `signedIn`). Re-auth zwraca `AuthOk` dopiero po nowym zdarzeniu, a bez nowego kończy się `ReauthTimedOut` (krótki timeout wstrzykiwany w teście). Błąd strumienia w konstruktorze nie wychodzi jako nieobsłużony. Jeśli `reauthTimeout` jest stałą, dodać opcjonalny parametr konstruktora do testów. (R1, R3)
4. [x] `apps/mobile/lib/account/application/finish_account_deletion.dart`: `FinishAccountDeletion(AccountApi)` z `Future<ServerDeleteOutcome> call()`, który woła `deleteAccount()`. Eksport w `account.dart` i provider `finishAccountDeletionProvider` w `account/presentation/account_providers.dart` (override w `app/`, jak `deleteAccountProvider`). (R2)
5. [x] `apps/mobile/lib/app/providers.dart`: override `finishAccountDeletionProvider` przez `FinishAccountDeletion(ApiAccount(ref.watch(restClientProvider).account))`. (R2)
6. [x] `apps/mobile/lib/app/account_gone.dart`: w `handle()`, po pokazaniu notki i przed wipe, `await` best effort `finishAccountDeletion()` z łapaniem wyjątków (wynik ignorowany), potem dotychczasowe wipe i `signOut`. Komentarz z uzasadnieniem (FR-016, kontrakt: wywołanie otwarte dla usuniętego konta). (R2)
7. [x] Testy: `apps/mobile/test/account/application/finish_account_deletion_test.dart` (przekazuje wynik portu) oraz `apps/mobile/test/app/account_gone_test.dart` (ProviderContainer z `FakeAuthGateway`, fałszywym `AccountApi`, fałszywym `clearLocalUserDataProvider`). Kolejność: delete, potem wipe, potem signOut. Porażka lub wyjątek delete nie blokuje wipe i signOut. Drugie wywołanie w trakcie nic nie robi. Brak zalogowanego usera nic nie robi. (R2)
8. [x] `.ai-flow/docs/app-flow.md` §8: zaktualizować wiersz 401 `ACCOUNT_DELETED` zgodnie z krokiem 6. (R2)
9. [x] `Makefile`, `lint-dart`: zamienić jawną listę katalogów na listę plików z `find lib test -name '*.dart'` z wykluczeniami jak w Approach (w `sh -c` kontenera; ścieżki względne do `apps/mobile`). (R4)
10. [x] Jednorazowo sformatować `apps/mobile/lib/account` i `apps/mobile/lib/reminders` (`dart format` w obrazie `FLUTTER_IMAGE`), jeśli nie są sformatowane, oraz pliki zmienione w krokach 1-7. (R4)
11. [x] `.ai-flow/docs/deploy.md`: krok "1. App identifier" opisuje ustawiony identyfikator `io.github.makuchpatryk.leantracker` i miejsca, które muszą się z nim zgadzać (Android, iOS, `compose.yaml`, `AppConfig.authCallbackUrl`, redirect URL w Supabase), bez instrukcji podmiany placeholdera. Zdanie o "Both mobile jobs" zamienić na jeden job `android`. W `scripts/app-id.sh:3` "build workflows" zmienić na workflow `build-mobile`. (R5)

## Edge cases and risks
- Użytkownik bez `lastSignInAt` w lokalnym obiekcie usera: re-auth kończy się `SocialSignInFailed` i usunięcie nie rusza. Bezpieczna strona, a Supabase ustawia to pole po każdym logowaniu. (Q2)
- Pierwszy zapis `lastSignInAt` ma precyzję sekund lub mikrosekund. Nowe logowanie OAuth jest zawsze później niż poprzednie, więc ścisłe porównanie wystarczy. (Q2)
- `AccountGone` na koncie usuniętym w całości (token jeszcze ważny): `DELETE` daje 204 (404 u dostawcy = sukces), bez skutków. Wygasły token daje 401 `UNAUTHORIZED`, który jest ignorowany. (Q3)
- `DELETE /v1/account` w `AccountGone` nie może wywołać `AccountGone` ponownie: ta trasa nigdy nie zwraca `ACCOUNT_DELETED`, a `_running` blokuje wejście w trakcie. (Q3)
- **[risk]** Dodatkowe wywołanie wydłuża wipe o czas odpowiedzi (do 10 s timeoutu Dio, offline krócej). Mitigation: wynik ignorowany, a wipe i signOut idą zawsze. (Q3)
- **[risk]** `find` w `lint-dart` może złapać nowy plik generowany spoza listy wykluczeń. Mitigation: wykluczenia zgodne z `analysis_options.yaml` i komentarz w Makefile. (Q4)
- **[risk]** Fałszywy `GoTrueClient` w testach (`implements` z `noSuchMethod`) może wymagać wyciszenia lintu w pliku testu. Mitigation: tylko w teście, z komentarzem. (Q1)

## Tests
- Funkcja świeżości logowania i re-auth na fałszywym strumieniu z historią: `test/auth/infrastructure/` (krok 3).
- `FinishAccountDeletion` i `AccountGone`: `test/account/application/`, `test/app/account_gone_test.dart` (krok 7).
- `test` stage / checks: `make lint` i `make test` po implementacji (`/ai-flow:checks`). Ręczny test na telefonie: usunięcie konta Google zalogowanego w tej samej sesji wymaga powrotu z przeglądarki.

## Done when
- Re-auth Google/Apple nie kończy się sukcesem bez nowego logowania w przeglądarce, nawet gdy w tej sesji aplikacji było wcześniejsze `signedIn` (R1).
- Błąd strumienia `onAuthStateChange` (np. offline refresh) nie daje nieobsłużonego wyjątku (R3).
- Po 401 `ACCOUNT_DELETED` telefon raz woła `DELETE /v1/account`, potem wipe i sign-out. Po naprawie dostawcy kolejne zalogowanie dokańcza usunięcie, a następne logowanie tymi danymi się nie udaje (R2).
- `make lint` sprawdza formatowanie wszystkich ręcznych plików Dart w `apps/mobile/lib` i `test` i przechodzi (R4).
- deploy.md, app-flow.md i `scripts/app-id.sh` opisują stan obecny (R2, R5).
- User action: ręczny test na telefonie (`make phone`) ścieżki usuwania konta Google/Apple.
