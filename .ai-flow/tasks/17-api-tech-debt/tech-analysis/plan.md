# Tech debt API: logowanie przez API, wspólny limit OFF, porządki serwera

## Goal
Cały ruch logowania i odświeżania sesji idzie przez API, telefon nie rozmawia z Supabase (usuwamy `supabase_flutter`). Limit i przerwa OFF oraz limity logowania liczy Redis, dla wszystkich instancji. Blokada usuwania konta jest w jednym miejscu. Upsert użytkownika nie zapisuje przy każdym żądaniu. Dokumentacja opisuje stan po zmianie. Wszystko w jednym wydaniu.

## Approach
- **[decision]** Nowy moduł API `auth` (`apps/api/internal/auth`) z endpointami `/v1/auth/*`. Adapter GoTrue w `internal/infrastructure/gotrue`, porty deklarowane przez moduł. Rejected: dopisanie do `account`, który robi tylko usuwanie. (analysis: Decisions Q3, Q4; AD2, AD3)
- **[decision]** PKCE trzyma API. Przy starcie logowania API generuje verifier i `state`, zapisuje verifier w Redis pod kluczem `state` z TTL 10 min i dokleja `state` do `redirect_to`. Wymiana `code` na sesję jest jednorazowa (GETDEL). Dotyczy OAuth, rejestracji z potwierdzeniem i resetu. Rejected: verifier po stronie telefonu. (Q1)
- **[trade-off]** Logowanie social i reset zależą od Redis, bo start i wymiana PKCE idą przez Redis. Zostaje, jak wybrano. Zapisane jako ryzyko. (Q2)
- **[decision]** Wymiana zwraca `flow` (`signin`, `signup`, `recovery`). Telefon po `recovery` przechodzi na ekran nowego hasła, jak dziś (stan `recovering`). (Q1; analysis UF-001)
- **[decision]** Telefon: `supabase_flutter` znika. Adapter `ApiAuthGateway` działa na `dio` (już w projekcie), a deep link `auth-callback` obsługuje `app_links`. Sesja (access, refresh, czas wygaśnięcia, user id) siedzi w `flutter_secure_storage` pod nowym kluczem. (Q3)
- **[fit]** Kontrakt najpierw (architecture: "Contract first"). Nowe ścieżki w `apps/api/openapi.yaml` z `security: []` dla publicznych. Nowe kody dopisane do zamkniętej listy `ErrorCode`. Kopia w mobile przez `make sync-contract`. (analysis: Decisions Q4; code-quality)
- **[fit]** Kody API mapuje na `AuthFailure` tylko `api_auth_failure.dart`. Ekrany i ARB bez zmian (analysis Q7). Błędy nie są już czytane z tekstu (AD5).
- **[decision]** Adres klienta bierze API z ostatniego wpisu `X-Forwarded-For` (dopisuje Cloud Run). Nigdy z pierwszego i nigdy nie przekazuje nagłówka od klienta. Ten sam adres idzie do `Sb-Forwarded-For` w wywołaniach GoTrue i do limitów API. Lokalnie bez XFF bierze `RemoteAddr`. (Q4; analysis Q9)
- **[decision]** Nowy sekret `AUTH_SECRET_KEY` (sb_secret_) jest `apikey` we wszystkich wywołaniach GoTrue z API. Wymaga go `Sb-Forwarded-For`. `AUTH_ADMIN_KEY` zostaje do usuwania użytkownika (AD19). Baza GoTrue to `AUTH_ADMIN_URL`, bo to ta sama wartość projektu. Nowej zmiennej nie dodajemy (DRY). (Q4)
- **[decision]** Limit logowania: 10 prób na konto i 50 na IP w oknie 15 min, liczone wszystkie próby. Liczy go port `LoginLimiter` na Redis (`platform/ratelimit`), przed wywołaniem GoTrue. Klucz konta to SHA-256 znormalizowanego e-maila, bez adresu w kluczu. Liczby w `kernel/limits`. Padnięty Redis: logowanie hasłem działa, ochrona zostaje po stronie dostawcy. (Q6; analysis Q9, Q10)
- **[decision]** Odświeżanie: `POST /v1/auth/refresh` przyjmuje refresh_token i zwraca nową parę. Telefon odświeża jednym lotem naraz (single-flight) i tylko wtedy, gdy access wygasa w ciągu 30 s. (Q5; analysis Q8)
- **[decision]** Upsert użytkownika w `platform/userregistry`: najpierw `select deleted_at`. Brak wiersza: `insert ... on conflict do nothing` i ponowny select. Stan konta jest sprawdzany przy każdym żądaniu, usunięte konto dostaje 401 od razu (analysis Q5). Wiersz `public.users` powstaje przy pierwszym żądaniu z tokenem po zalogowaniu, nie przy rejestracji (analysis Q16).
- **[decision]** Blokada w jednym miejscu: stała SQL w `kernel/userlock` (pakiet bez frameworka). Używają jej `sync/internal/infrastructure/unit_of_work.go` i `account/internal/infrastructure/user_data.go`. Account nie importuje sync (AD3). (analysis Q14)
- **[decision]** Silnik sync: 401 zatrzymuje synchronizację tylko wtedy, gdy żądanie poszło z tokenem. 401 bez tokenu (odświeżenie nie przeszło) to ponowienie z backoffem. Interceptor Dio oznacza żądanie bez tokenu. (Q5; analysis Q8)
- **[decision]** Kolejność wdrożenia: najpierw API, potem aplikacja. Stara aplikacja działa dalej, bo jej ścieżka do Supabase się nie zmienia. Sekrety `AUTH_URL` i `AUTH_PUBLIC_KEY` usuwamy po wydaniu aplikacji. (analysis Q13)
- **[docs to update]** `architecture.md`: tabela modułów (`auth` w API i w mobile), wiersze stacku ("Mobile auth client", "Rate limits"), diagram systemu (telefon rozmawia z API), AD19 (ścieżka logowania), nowy AD22 (logowanie przez API, PKCE w Redis, sekret). `app-flow.md`: sekcje 1, 2, 6, 7, 8, 9. `deploy.md`: tabela sekretów, krok Supabase "Enable IP address forwarding", sekcja "Changing the auth provider". `prd.md`: §14 i NFR-004 (aplikacja nie zawiera klucza Supabase). `privacy-policy.md`: hasło przechodzi przez nasz serwer i nie jest zapisywane, licznik prób używa adresu sieciowego (PL i EN). `local-android-testing.md`: diagramy logowania i `mobile-env`. `README.md` i `apps/mobile/README.md`: konfiguracja aplikacji (zostaje `API_BASE_URL`).

## Steps
1. [x] `apps/api/openapi.yaml`: dodać `POST /v1/auth/sign-up`, `POST /v1/auth/sign-in`, `POST /v1/auth/oauth/start`, `POST /v1/auth/exchange`, `POST /v1/auth/refresh`, `POST /v1/auth/reset`, `PUT /v1/auth/password` (Bearer), `POST /v1/auth/sign-out` (Bearer). Publiczne z `security: []`. Schematy `Session` (access_token, refresh_token, expires_at, user_id), `AuthStarted` (url) i odpowiedź exchange (Session + flow). Reset zawsze 202, bez ujawniania konta. `ErrorCode` += `WRONG_CREDENTIALS`, `EMAIL_NOT_CONFIRMED`, `EMAIL_ALREADY_REGISTERED`, `AUTH_CODE_INVALID`, `AUTH_UNAVAILABLE`. Potem `make sync-contract`, `make gen`, `make check-contract`.
2. [x] `apps/api/internal/kernel/limits`: `LoginAttemptsPerAccount = 10`, `LoginAttemptsPerIP = 50`, `LoginWindow = 15 min`, `PKCEStateTTL = 10 min`. Wartości w jednym miejscu, test kontraktu tam, gdzie dotyczy.
3. [x] `apps/api/internal/kernel/userlock`: stała SQL blokady. Usunąć dwie kopie z `sync/.../unit_of_work.go` i `account/.../user_data.go` i używać stałej.
4. [x] `apps/api/internal/platform/ratelimit`: metody `Put` (SET NX EX) i `Take` (GETDEL) na tym samym kliencie Redis, dla store PKCE. Jeden klient w `cmd/api`.
5. [x] `apps/api/internal/platform/userregistry/userregistry.go`: najpierw select, insert `on conflict do nothing` tylko przy braku wiersza, potem select. Stan konta bez zmian.
6. [x] `apps/api/internal/platform/httpapi/router.go`: `isPublic` obejmuje dokładne ścieżki publiczne auth (POST). `userregistry` je pomija (brak user id w kontekście).
7. [x] `apps/api/internal/platform/config/config.go`: `AUTH_SECRET_KEY` wymagany. Błąd nazywa zmienną, nie podaje wartości.
8. [x] `apps/api/internal/auth/`: `auth.go` (wejście `New`), `internal/domain` (Session, Flow, błędy domenowe), `internal/application` (SignUp, SignIn, StartOAuth, Exchange, Refresh, RequestReset, SetPassword, SignOut; porty `Provider`, `PKCEStore`, `LoginLimiter`, `Clock`), `internal/infrastructure/gotrue` (adapter HTTP: `apikey` = AUTH_SECRET_KEY, `Sb-Forwarded-For` z adresu z kontekstu, mapowanie po `error_code`, treść błędu nie wraca do klienta), `internal/transport` (handlery strict, adres z ostatniego XFF, mapowanie na kody kontraktu). Exchange: GETDEL state; brak wpisu = AUTH_CODE_INVALID; potem GoTrue `/token?grant_type=pkce`.
9. [x] `apps/api/cmd/api/main.go` i `server.go`: składanie `auth.New`, osadzenie `*auth.Handler` w `apiServer`, baza GoTrue z `AuthAdminURL`.
10. [x] `compose.yaml`: `GOTRUE_SECURITY_SB_FORWARDED_FOR_ENABLED: "true"`; API dostaje `AUTH_SECRET_KEY` (lokalnie z `.cache/auth/service-role.jwt`; lokalny GoTrue nie sprawdza `apikey`). `Makefile` (`run-api`) i `.env.example` z nową zmienną.
11. [x] `apps/mobile/pubspec.yaml`: usunąć `supabase_flutter`, dodać `app_links`. `make gen-dart` po kroku 1 i `flutter pub get` w kontenerze.
12. [x] `apps/mobile/lib/auth/infrastructure/`: usunąć `supabase_auth_gateway.dart`, `auth_factory.dart`, `auth_error_mapping.dart`, `secure_session_storage.dart`. Dodać `api_auth_gateway.dart` (implementuje `AuthGateway` na `dio`), `auth_session_store.dart` (nowy klucz; kasuje stary `lean_tracker_supabase_session`), `auth_callback.dart` (app_links: czyta `code`, `state`, `error`, woła exchange, przekazuje `flow`). `auth_adapter.dart` zostaje tylko, jeśli `dispose` jest potrzebne.
13. [x] `api_auth_gateway.dart`: `accessToken()` z single-flight odświeżaniem. Odmowa API (401) = wylogowanie lokalne. Błąd sieci lub 503 = sesja zostaje, zwracany jest stary token albo null bez wylogowania. Strumień `status`: signedIn, signedOut, awaitingConfirmation (sign-up bez sesji), recovering (flow=recovery).
14. [x] `apps/mobile/lib/auth/infrastructure/api_auth_failure.dart` (nowy): WRONG_CREDENTIALS, EMAIL_NOT_CONFIRMED, EMAIL_ALREADY_REGISTERED to odpowiedniki `AuthFailure`. AUTH_UNAVAILABLE = NoConnection. RATE_LIMITED = UnknownAuthFailure (bez nowego tekstu, Q7). AUTH_CODE_INVALID = UnknownAuthFailure.
15. [x] `apps/mobile/lib/app/config.dart`, `bootstrap.dart`, `providers.dart`, `http_client.dart`: usunąć `AUTH_PROVIDER`, `AUTH_URL`, `AUTH_PUBLIC_KEY` (`missingKeys` tylko dla `API_BASE_URL`), usunąć `initAuth`, gateway to `ApiAuthGateway`. Interceptor oznacza żądania bez tokenu w `options.extra`.
16. [x] `apps/mobile/lib/sync/infrastructure/api_sync.dart`, `application/sync_outcome.dart`, `application/sync_engine.dart`: 401 bez tokenu = `retry` (backoff), 401 z tokenem = `unauthorized` (stop). `ACCOUNT_DELETED` bez zmian.
17. [x] `apps/mobile/lib/app/account_adapters.dart`: `AuthReauthenticator` przez API. Hasło: `POST /v1/auth/sign-in` i sprawdzenie user id. Google/Apple: `oauth/start` z purpose reauth, potem exchange. Klienckie porównanie `lastSignInAt` usunąć, świeżość sprawdza API (`auth_time`, AD17).
18. [x] Konfiguracja buildu bez Supabase: `apps/mobile/env/example.json`, `scripts/mobile-env.sh` (bez AUTH_*), `scripts/phone.sh` (bez przekierowania portu Auth), `.github/workflows/build-mobile.yml` (bez `--dart-define` AUTH_*).
19. [x] Testy Dart (pisane, nie uruchamiane przez Claude): `test/auth/infrastructure/api_auth_gateway_test.dart`, `auth_session_store_test.dart`, testy `api_sync` (401 z tokenem i bez tokenu), `test/app/config_test.dart`. Usunąć `supabase_auth_gateway_test.dart`, `auth_factory_test.dart`, `auth_error_mapping_test.dart`. Poprawić `test/app/sync_wiring_test.dart`.
20. [x] Dokumenty z listy "docs to update" (architecture, app-flow, deploy, prd, privacy-policy, local-android-testing, README, apps/mobile/README). Architecture dostaje AD22.

## Edge cases and risks
- Access wygasł, API lub GoTrue nie odpowiada -> sesja zostaje, sync ponawia z backoffem, bez wylogowania (Q5).
- Odświeżenie odrzucone jednoznacznie (np. konto usunięte) -> wylogowanie (analysis Q8).
- Odpowiedź odświeżenia zginęła po stronie telefonu, a GoTrue już zużył token -> ponowienie tym samym tokenem w oknie reuse; po jego zamknięciu GoTrue unieważnia rodzinę tokenów i użytkownik się wylogowuje.
- Link z maila (potwierdzenie, reset) otwarty po 10 min albo na innym urządzeniu, bez wpisu `state` -> AUTH_CODE_INVALID, komunikat o błędzie linku, bez wylogowania.
- Rejestracja na istniejący e-mail: GoTrue zwraca użytkownika bez identities -> EMAIL_ALREADY_REGISTERED (jak dziś, `isExistingUserSignUp`).
- Konto niepotwierdzone -> EMAIL_NOT_CONFIRMED. Konto widoczne tylko u dostawcy, nie na naszej liście do momentu pierwszego żądania z tokenem (analysis Q16).
- Ponowne logowanie hasłem innym kontem przy usuwaniu -> NotYourAccount, wylogowanie, konto nietknięte (jak dziś).
- Świeżość logowania przy usuwaniu: API czyta `auth_time` z tokenu GoTrue (już działa w `DELETE /v1/account`). Klient nie ma własnej logiki.
- Stara sesja SDK w telefonie: klucz nie jest czytany, a stary wpis jest kasowany -> jedno ponowne logowanie (analysis Q6).
- **[risk]** Redis (Upstash) padł -> Google, Apple i reset (start i wymiana) nie działają, logowanie hasłem działa. Łamie analysis Q10 dla logowania social. Zostaje, jak wybrano w Q2. Komunikat AUTH_UNAVAILABLE, bez wylogowania.
- **[risk]** Brak włączonego Sb-Forwarded-For w projekcie Supabase -> wszystkie logowania dzielą jeden kubełek 150/5 min i dostają 429. Włączyć przed wdrożeniem API, sprawdzić po nim.
- **[risk]** Ostatni wpis XFF na Cloud Run: źródła są wtórne (fora, PR-y), nie oficjalna dokumentacja. Sprawdzić po wdrożeniu: curl z fałszywym `X-Forwarded-For`, odczyt adresu w logu.
- **[risk]** Czy GoTrue zachowuje `state` z `redirect_to` przy dopisywaniu `code` nie jest sprawdzone. Przed wydaniem przejść przepływ na lokalnym stacku. Jeśli nie zachowuje, plan wymaga zmiany klucza PKCE.
- **[risk]** `AUTH_SECRET_KEY` daje pełny dostęp do Auth, tak jak service role. Tylko env i GitHub Secrets, nigdy w logach ani w kodzie.
- **[risk]** Hasło przechodzi przez nasz serwer (analysis Q17). Nie jest zapisywane ani logowane. Test sprawdza, że treść żądania nie trafia do logu.
- **[risk]** Limit 50/15 min na IP: osoby za wspólnym NAT mogą dostać 429 (Q6).
- **[risk]** Gdy API nie działa, nikt nowy się nie zaloguje (analysis Q17). Przed wydaniem każda metoda logowania sprawdzona ręcznie.
- **[risk]** Wartość okna reuse refresh tokenu w hostowanym projekcie nie jest znana. Sprawdzić przed wydaniem.
- **[risk]** Komunikat o przekroczonym limicie to ogólny błąd (Q7: bez nowych tekstów). Użytkownik może nie wiedzieć, że ma czekać.
- **[risk]** Token sesji recovery pozwala wywołać całe API, tak jak dziś. Zaakceptowane, bez zmiany.
- **[trade-off]** Każde logowanie to dodatkowy hop telefon -> API -> GoTrue. Koszt kilkudziesięciu ms, akceptowalny dla jednego autora.

## Tests
- Go unit (`make test-go`): `auth/internal/application` z fałszywymi portami: sign-up z potwierdzeniem, limit konta i IP daje RATE_LIMITED bez wywołania GoTrue, Redis padł -> hasło działa, exchange bez state -> AUTH_CODE_INVALID i state zużyty jednorazowo, odrzucone odświeżenie -> 401, GoTrue 5xx -> AUTH_UNAVAILABLE, reauth hasłem innym kontem -> NotYourAccount. Covers steps 8, 2, 4 (Q1, Q2, Q4, Q6).
- Go unit: `auth/internal/infrastructure/gotrue` na `httptest` z fałszywym GoTrue: `apikey` = AUTH_SECRET_KEY, `Sb-Forwarded-For` z ostatniego XFF, klient nie nadpisuje nagłówka, mapowanie po `error_code` a nie po tekście, hasło nie trafia do logu. Covers step 8 (Q4).
- Go unit: adres klienta w `transport`: XFF z jednym wpisem, z wieloma (bierze ostatni), brak XFF (RemoteAddr). Covers step 8 (Q4).
- Go unit: `platform/httpapi/router_test.go`: publiczne auth bez JWT przechodzą, reszta 401, `userregistry` nie wołany na publicznych. Covers step 6.
- Go DB (`make test-go-db`): `platform/userregistry` - znany użytkownik to jedno zapytanie bez insertu, równoległe pierwsze żądania nie dają błędu. Covers step 5 (analysis Q5).
- Go DB (`make test-go-db`): `account/internal/infrastructure/user_data_test.go` - `DeleteAll` czeka na trwającą synchronizację (blokada `kernel/userlock` z innej transakcji). Covers step 3 (analysis Q14).
- Dart (pisane, `make test-dart` tylko na Twoją prośbę): `api_auth_gateway_test.dart` (single-flight, błąd sieci zachowuje sesję, 401 wylogowuje, mapowanie kodów, flow recovery), `auth_session_store_test.dart` (stary klucz kasowany), `api_sync` (401 z tokenem i bez). Covers steps 13, 14, 16 (Q5).
- For the `test` stage: lokalny stack (`make up`, `make phone`) i przepływ PKCE z `state` w redirect_to (step 8). Ręczne sprawdzenie na telefonie każdej metody logowania (Q17).

## Done when
- `make lint`, `make test-go`, `make test-go-db` i `make check-contract` są zielone.
- `make lint-dart` jest zielone. `make test-dart` odpala się tylko na Twoją prośbę.
- `grep -r supabase apps/mobile/lib apps/mobile/pubspec.yaml` nie zwraca nic poza komentarzami o starym kluczu w `auth_session_store.dart`.
- Dokumenty z listy zaktualizowane, AD22 w `architecture.md`.
- User action: w hostowanym projekcie Supabase włączyć "Enable IP address forwarding" i dodać `AUTH_SECRET_KEY` w GitHub Secrets, przed pierwszym wdrożeniem API.
- User action: przed wydaniem sprawdzić lokalnie, że GoTrue zachowuje `state` w `redirect_to` i że wartość okna reuse refresh tokenu jest znana.
- User action: po wdrożeniu API sprawdzić na Cloud Run, że ostatni wpis XFF to adres klienta (curl z fałszywym nagłówkiem).
- User action: na telefonie sprawdzić każdą metodę: hasło, Google, Apple, reset, zmiana hasła, odświeżenie po wygaśnięciu tokenu offline, usuwanie konta hasłem i przez Google.
- User action po wydaniu aplikacji: usunąć sekrety `AUTH_URL` i `AUTH_PUBLIC_KEY` z GitHub. `AUTH_PROVIDER` zostaje, bo czyta go API.
- `[risk]` Redis jako zależność logowania social zostaje (Q2). Zapisane w ryzykach, bez zmiany.
