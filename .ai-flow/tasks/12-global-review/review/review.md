# Review: 12-global-review

## Round 1

Reviewed 2026-12-19 18:08 — scope: repo (apps/api, apps/mobile, workflows, Makefile, scripts, compose; bez kodu generowanego) — workspace: main (current checkout) — checks: none

### Important
- [x] R1 Re-autentykacja Google/Apple przed usunięciem konta przechodzi na starym zdarzeniu `signedIn` — apps/mobile/lib/auth/infrastructure/supabase_auth_gateway.dart:223 -> fix-review-1.md
  - Source: PRD FR-016 (usunięcie konta tylko po ponownym uwierzytelnieniu), architecture.md AD17 ("re-authentication goes through new `AuthGateway` methods"), code-quality.md (correctness)
  - Issue: `reauthenticateWithProvider` po otwarciu przeglądarki czeka na `_auth.onAuthStateChange.firstWhere((s) => s.event == AuthChangeEvent.signedIn)`. W gotrue 2.27.3 (pubspec.lock) `onAuthStateChange` to `ReplaySubject` (`gotrue_client.dart:94`), który nowemu słuchaczowi odtwarza wszystkie wcześniejsze zdarzenia i błędy procesu. Użytkownik, który w tej sesji aplikacji zalogował się przez Google/Apple, ma w historii `signedIn` z tym samym `user.id`, więc `firstWhere` kończy się od razu, sprawdzenie id przechodzi i `DeleteAccount` woła `DELETE /v1/account`, zanim użytkownik cokolwiek potwierdził w przeglądarce. Odwrotnie: odtworzony stary błąd strumienia (np. nieudane odświeżenie tokenu offline) od razu kończy re-auth porażką, choć przeglądarka jest już otwarta.
  - Evidence: `final state = await _auth.onAuthStateChange.firstWhere((s) => s.event == AuthChangeEvent.signedIn).timeout(reauthTimeout);`
  - Expected: re-autentykacja przez dostawcę kończy się sukcesem tylko na zdarzeniu `signedIn`, które powstało po uruchomieniu tego konkretnego logowania OAuth; zdarzenia i błędy sprzed wywołania nie mają wpływu na wynik. Zachowanie pokryte testem z fałszywym strumieniem, który ma w historii wcześniejsze `signedIn`.
  - Why: usunięcie konta (nieodwracalne, BR-016) bez wymaganego potwierdzenia tożsamości; przypadkowe dotknięcie "Kontynuuj z Google" w dialogu kasuje konto i wszystkie dane.

### Minor
- [x] R2 Pół-usunięte konto (502 `ACCOUNT_DELETE_FAILED`) nie da się dokończyć z aplikacji — apps/mobile/lib/app/account_gone.dart:16 -> fix-review-1.md
  - Source: PRD FR-016 (kryterium: "sign-in with the same credentials fails"), openapi.yaml `DELETE /v1/account` ("this one stays open, so repeating it finishes a deletion that stopped half way"), apps/api/internal/account/internal/application/delete_account.go:35-38
  - Issue: po 502 serwer ma już tombstone, więc każde inne wywołanie API odpowiada 401 `ACCOUNT_DELETED`. Aplikacja reaguje na to zawsze tak samo (`AccountGone.handle`: wipe + sign out), a jedynym miejscem, które woła `DELETE /v1/account`, jest dialog usuwania. Gdy usunięcie u dostawcy nie uda się od razu (np. zły `AUTH_ADMIN_KEY`, chwilowa awaria), pierwszy cykl sync (retry, resume po powrocie z przeglądarki, kolejne logowanie) wylogowuje użytkownika; po ponownym zalogowaniu sync od razu znowu dostaje `ACCOUNT_DELETED` i wylogowuje. Konto u dostawcy auth (e-mail, tożsamość) zostaje na zawsze, a logowanie tymi danymi dalej działa.
  - Evidence: `await _ref.read(clearLocalUserDataProvider)(); await gateway.signOut();` (brak ścieżki, która dla `ACCOUNT_DELETED` ponawia `DELETE /v1/account`)
  - Expected: konto, którego usunięcie zatrzymało się po stronie dostawcy auth, da się dokończyć z aplikacji (zachowanie opisane w kontrakcie: powtórzenie `DELETE /v1/account`), a po dokończeniu logowanie tymi danymi się nie udaje; app-flow.md opisuje ten przypadek.
  - Why: dane osobowe (konto u dostawcy) zostają wbrew FR-016/BR-016, a użytkownik nie ma sposobu, by to naprawić.

- [x] R3 Subskrypcja `onAuthStateChange` bez `onError` — apps/mobile/lib/auth/infrastructure/supabase_auth_gateway.dart:24 -> fix-review-1.md
  - Source: code-quality.md ("Errors: errors are values ... mapped once at the edge"; Boundaries), dokumentacja gotrue 2.27.3 (`onAuthStateChange`: "You **must** supply an `onError` handler ... otherwise Dart will rethrow the error as an unhandled zone exception")
  - Issue: gotrue wysyła błędy odświeżania sesji (np. brak sieci) jako błędy strumienia (`notifyException`). Bramka słucha bez `onError`, więc każdy taki błąd jest nieobsłużonym wyjątkiem strefy.
  - Evidence: `_subscription = _auth.onAuthStateChange.listen(_onAuthState);`
  - Expected: błędy strumienia stanu auth są obsłużone w adapterze (nie wychodzą jako nieobsłużone wyjątki) i nie zmieniają `AuthStatus` w sposób niezamierzony; brak sieci przy odświeżeniu nie daje unhandled error.
  - Why: nieobsłużone wyjątki przy każdym odświeżeniu offline (logi, potencjalny crash w zależności od handlera błędów), sprzeczne z zasadą mapowania błędów na brzegu.

- [x] R4 `make lint` nie sprawdza formatowania modułów `account` i `reminders` — Makefile:76 -> fix-review-1.md
  - Source: code-quality.md ("Lint: `make lint` (`lint-go`, `lint-dart`) must be clean"), architecture.md (moduły `account`, `reminders` na mobile)
  - Issue: `dart format --set-exit-if-changed` dostaje jawną listę katalogów, w której brakuje `lib/account` i `lib/reminders` (dodanych w M7). CI (job `lint`) nie wykryje źle sformatowanego kodu w tych modułach.
  - Evidence: `dart format --output=none --set-exit-if-changed lib/main.dart lib/app lib/kernel lib/ui lib/auth lib/settings lib/diary lib/products lib/summary lib/sync test`
  - Expected: `make lint` sprawdza formatowanie całego ręcznie pisanego kodu w `apps/mobile/lib` (w tym `account` i `reminders`), z pominięciem tylko kodu generowanego; nowy moduł nie wymaga pamiętania o dopisaniu go do listy.
  - Why: reguła "lint clean" nie obowiązuje dla dwóch modułów; dryf formatowania przechodzi przez CI.

- [x] R5 Nieaktualny deploy.md: identyfikator aplikacji i liczba jobów mobilnych — .ai-flow/docs/deploy.md:78 -> fix-review-1.md
  - Source: deploy.md "Owner setup → 1. App identifier"; commit `4d91707 chore: set real application id` (repo ma już `io.github.makuchpatryk.leantracker`: `config.dart:66`, `compose.yaml`, `MainActivity.kt`)
  - Issue: dokument nadal mówi, że repo ma placeholder `io.github.example.leantracker` i każe go podmienić, oraz że "Both mobile jobs run `scripts/app-id.sh`" (linia 85), choć `build-mobile.yml` ma jeden job `android`. Komentarz w `scripts/app-id.sh:3` też mówi o "build workflows" w liczbie mnogiej.
  - Evidence: `The repo still carries the placeholder \`io.github.example.leantracker\`.` / `Both mobile jobs run \`scripts/app-id.sh\` first`
  - Expected: deploy.md opisuje stan obecny: identyfikator jest ustawiony (jaki i gdzie musi być zgodny, np. redirect URL w Supabase), guard `app-id.sh` uruchamia jeden job; brak instrukcji podmiany placeholdera.
  - Why: właściciel przy pierwszym wdrożeniu dostaje błędne kroki (a deploy.md jest jedynym źródłem procedury "Owner setup").

### Cosmetic
- R6 Nieaktualny komentarz o wierszach Open Food Facts — apps/api/internal/account/internal/infrastructure/user_data.go:34 (not selected)
  - Source: architecture.md AD13 (migracja `0009` usunęła wiersze `source = off`; API nie przechowuje produktów OFF)
  - Issue: komentarz mówi "Open Food Facts rows have no owner and stay", a takich wierszy już nie ma.
  - Evidence: `// rest, shared ones too: a deleted account leaves nothing behind (BR-016). Open Food Facts rows have // no owner and stay.`
  - Expected: komentarz zgodny z AD13 (bez wzmianki o pozostających wierszach OFF).
  - Why: myli czytelnika co do modelu danych.

- R7 Doc-komentarze przy złych deklaracjach — apps/mobile/lib/app/providers.dart:309, apps/mobile/lib/auth/infrastructure/supabase_auth_gateway.dart:13 (not selected)
  - Source: code-quality.md ("Comments: explain why"; Principle of least surprise)
  - Issue: nad `_SignedOutMeals` są dwa doc-komentarze (pierwszy opisuje `_SignedOutEntries`, które go nie ma); opis klasy `SupabaseAuthGateway` ("[AuthGateway] over Supabase Auth...") jest przyklejony do stałej `reauthTimeout`.
  - Evidence: `/// Stands in while nobody is signed in, so a screen ... /// Stands in while nobody is signed in: no meals, nothing can be written.`
  - Expected: każdy doc-komentarz stoi nad deklaracją, którą opisuje; `_SignedOutEntries` i `SupabaseAuthGateway` mają swoje opisy.
  - Why: dokumentacja w IDE pokazuje zły opis.

- R8 Rozbita grupa importów biblioteki standardowej — apps/api/internal/sync/internal/application/push.go:4 (not selected)
  - Source: code-quality.md (Go — `gofmt`, `goimports`; .golangci.yml formatters)
  - Issue: `"time"` stoi w osobnym bloku przed `"context"`, `"encoding/json"`, `"fmt"`.
  - Evidence: `import (\n\t"time"\n\n\t"context"\n\t"encoding/json"\n\t"fmt"`
  - Expected: importy standardowe w jednej posortowanej grupie, jak w pozostałych plikach.
  - Why: niespójność stylu.

Verdict: changes requested (5 items)
