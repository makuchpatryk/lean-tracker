# Uniezależnienie od Supabase: wymienialna baza i auth

## Goal
Schemat bazy działa na zwykłym Postgresie bez tabel i ról Supabase, a auth (API i mobile) jest wybierany konfiguracją za portami, z neutralnymi nazwami zmiennych. Supabase zostaje jednym z adapterów, nie założeniem całego kodu.

## Approach
- **[decision]** Własna tabela `public.users(id uuid pk, created_at, deleted_at)` zastępuje `auth.users`; FK z `on delete cascade` z tabel danych wskazują na nią. Wiersz powstaje przy pierwszym zapisie, usunięcie konta ustawia `deleted_at` i nie kasuje wiersza (tombstone), więc ważny jeszcze token nie wskrzesi konta. Rejected: brak FK i tabeli (ACCOUNT_DELETED wymagałoby wywołania HTTP do dostawcy auth przy syncu); zostawienie `auth.users` z atrapą. (Q1)
- **[decision]** Wiersz `public.users` tworzy middleware po weryfikacji JWT: jeden upsert zwracający `deleted_at`; `deleted_at` ustawione = `401 ACCOUNT_DELETED` na każdym uwierzytelnionym endpoincie, nie tylko w sync. Moduły nic o tym nie wiedzą. Rejected: ensureUser w każdym module; endpoint `/v1/me` wołany przez apkę (zależny od klienta). (Q3)
- **[decision]** Neutralna konfiguracja i wybór adaptera: API czyta `AUTH_JWKS_URL`, `AUTH_AUDIENCE` (domyślnie `authenticated`), opcjonalne `AUTH_ISSUER`, `AUTH_PROVIDER` (dziś tylko `supabase`) oraz `AUTH_ADMIN_URL` i `AUTH_ADMIN_KEY` dla adaptera usuwania konta; nieznany provider = błąd startu. Mobile czyta `AUTH_PROVIDER`, `AUTH_URL`, `AUTH_PUBLIC_KEY`; `supabase_flutter` tylko w `auth/infrastructure`, wejście przez fabrykę. Rejected: same zmienione nazwy bez wyboru adaptera; drugi adapter pisany teraz (nic go nie używa). (Q2)
- **[decision]** Migracje 0001-0005 edytowane w miejscu (hostowana baza jest pusta), nowa `0000_users.sql` idzie pierwsza. `enable row level security` zostaje; `revoke ... from anon, authenticated` owinięte w blok działający tylko gdy role istnieją, więc na Supabase dalej blokuje publiczne API danych, a na zwykłym Postgresie jest no-op. Atrapa `db/local/00_auth_stub.sql` znika. Rejected: nowa migracja `0008` przepinająca FK (zwykły Postgres dalej wymagałby atrapy). (Q4)
- **[decision]** Lokalny stack (`supabase/postgres` + GoTrue w compose) bez zmian; dowód przenośności w CI: migracje i testy Go DB na oficjalnym `postgres:17` (z `pg_trgm`), bez atrapy. Rejected: całe lokalne DB na zwykłym Postgresie (ryzyko dla lokalnego logowania); brak dowodu w CI. (Q5)
- **[fit]** Port `application.AuthAdmin` (account) i port `domain.Users` (sync) już istnieją, więc zmiana to nowe adaptery i konfiguracja, bez ruszania domeny (architecture.md: frameworki to detale na krawędzi, AD3, AD11). (Q2)
- **[trade-off]** Jedno zapytanie do bazy na uwierzytelniony request w zamian za jedno miejsce odpowiedzialne za tożsamość i brak zależności od klienta. Bez cache na starcie; cache TTL tylko aktywnych id dopiero, gdy pomiar NFR-001 pokaże regres. (Q3)
- **[docs to update]** `architecture.md` (wiersze stacku "Mobile auth client" i "Database and auth", AD17, nowe AD19 o `public.users` i adapterach auth), `deploy.md` (nazwy sekretów `AUTH_*`, migracja `0000`, sekcja "jak wymienić dostawcę auth i bazę"), `app-flow.md` (ACCOUNT_DELETED w middleware), `README.md` (linia o `auth.users`, nazwy zmiennych), `apps/mobile/README.md`, `local-android-testing.md` (nazwy zmiennych), `.env.example`. (Q2, Q3)

## Steps
1. [x] Baza: dodaj `apps/api/db/migrations/0000_users.sql` (`public.users`: `id uuid primary key`, `created_at timestamptz not null default now()`, `deleted_at timestamptz`; RLS włączone, guarded revoke). W `0001`-`0005` zamień `references auth.users(id)` na `references public.users(id)` i opakuj `revoke ... from anon, authenticated` w blok `do $$ ... if exists (select from pg_roles ...)`. Usuń `db/local/00_auth_stub.sql`; popraw pętlę w `Makefile` (`db-migrate`) i listę plików w `account/internal/infrastructure/user_data_test.go`. Dodaj test DB: gdy rola `anon` istnieje, `has_table_privilege('anon', ..., 'select')` jest fałszem dla `public.users` i tabel danych.
2. [x] Nowy pakiet `apps/api/internal/platform/userregistry`: `Ensure(ctx, id) (active bool, err)` jednym upsertem (`insert ... on conflict (id) do update set id = excluded.id returning deleted_at is null`, bezpieczny przy wyścigu dwóch pierwszych requestów) oraz middleware: gdy w kontekście jest user id (`requestuser`), woła `Ensure`; nieaktywny = `401` z kodem `ACCOUNT_DELETED`, błąd bazy = `500`; brak user id (trasy publiczne) przepuszcza. Podłącz w `cmd/api/main.go` zaraz za `jwtauth.Middleware`. Jeśli `ACCOUNT_DELETED` nie jest jeszcze udokumentowany jako `401` dla wszystkich uwierzytelnionych operacji, dodaj do `openapi.yaml`, uruchom `make gen` i `make sync-contract`. Testy: Ensure (nowy, powtórny, tombstone, równoległe wywołania), middleware (aktywny, usunięty, trasa publiczna, błąd bazy).
3. [x] sync: `sync/internal/infrastructure/users.go` pyta `public.users` (`exists ... and deleted_at is null`) zamiast `auth.users`; port `domain.Users` bez zmian. Zaktualizuj testy sync.
4. [x] account: usunięcie konta w jednej transakcji kasuje dane użytkownika i ustawia `deleted_at = now()` na wierszu `public.users` (nie kasuje go), potem woła `AuthAdmin.DeleteUser`; powtórne wywołanie kończy przerwane usuwanie jak dziś. Zaktualizuj komentarz o kaskadzie w `user_data.go` i `user_data_test.go`.
5. [x] Zamień w 4 testach DB (settings, sync, diary, account) `insert into auth.users` / `delete from auth.users` na `public.users`.
6. [x] Konfiguracja API: w `platform/config` zamień `SUPABASE_JWKS_URL`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` na `AUTH_JWKS_URL`, `AUTH_ADMIN_URL`, `AUTH_ADMIN_KEY` i dodaj `AUTH_AUDIENCE` (domyślnie `authenticated`), `AUTH_ISSUER` (opcjonalne), `AUTH_PROVIDER` (wymagane, dozwolone `supabase`). `jwtauth.NewVerifier` przyjmuje audience i issuer (issuer sprawdzany tylko gdy ustawiony). W `account` zmień `NewAuthAdmin` na fabrykę po `AUTH_PROVIDER`; adapter GoTrue zostaje jako `supabase` (przemianuj typ), nieznany provider = błąd startu. Zaktualizuj `config_test.go`, `verifier_test.go` i testy adaptera.
7. [x] Pliki środowiskowe: przemianuj zmienne w `compose.yaml`, `.env.example`, `Makefile` (cele `auth-keys`, `service-role-key`, `run-api`), `.github/workflows/deploy-api.yml` i `build-mobile.yml` (nazwy sekretów `AUTH_*`, w tym `AUTH_PUBLIC_KEY` zamiast `SUPABASE_ANON_KEY`).
8. [x] Mobile: w `auth/infrastructure` dodaj fabrykę (`initAuth(config)` i `createAuthGateway(...)` wybierane po `AUTH_PROVIDER`; `supabase` = dotychczasowy `Supabase.initialize` z `bootstrap.dart` i `SupabaseAuthGateway`), wyeksponuj przez `auth/auth.dart`. `app/bootstrap.dart` i `app/providers.dart` nie importują już `supabase_flutter`. `app/config.dart` czyta `AUTH_PROVIDER`, `AUTH_URL`, `AUTH_PUBLIC_KEY`. Sprawdź, że klient HTTP obsługuje `401 ACCOUNT_DELETED` z dowolnego endpointu tak samo jak z sync (wipe lokalnych danych, bez pętli odświeżania tokenu). Zaktualizuj `apps/mobile/env/example.json`, `config_test.dart`, dodaj test fabryki (nieznany provider = błąd).
9. [x] CI: nowy cel `Makefile` (np. `test-portable-schema`): startuje jednorazowy `postgres:17` na osobnym porcie, stosuje wszystkie migracje (ta sama pętla co `db-migrate`), uruchamia testy Go DB przeciwko niemu (sprawdź, jak `test-go-db` wybiera URL) i sprząta kontener; dodaj do joba `test-db` w `ci.yml`.
10. [x] Docs: zaktualizuj pliki z listy `[docs to update]`, w tym krótką sekcję w `deploy.md` "jak wymienić dostawcę auth i bazę" (nowy adapter + `AUTH_PROVIDER` po stronie API i mobile, `DATABASE_URL`, wymagane `pg_trgm`).

## Edge cases and risks
- Dwa równoległe pierwsze requesty tego samego nowego użytkownika -> upsert `on conflict` w jednym zapytaniu, bez błędu unikalności (Q3)
- Użytkownik z tombstone ma jeszcze ważny token (do ok. godziny) -> każdy endpoint `401 ACCOUNT_DELETED`, konto nie wraca (Q1, Q3)
- Trasy publiczne (np. `/v1/health`) -> middleware nie ma user id w kontekście i przepuszcza bez zapytania do bazy (Q3)
- Baza niedostępna przy sprawdzaniu usera -> `500`, nie `401`, żeby klient nie wylogowywał użytkownika (Q3)
- Lokalne bazy zbudowane ze starych migracji -> `make db-reset` (migracje 0001-0005 zmienione w miejscu) (Q4)
- **[risk]** Dodatkowe zapytanie na każdy uwierzytelniony request może pogorszyć NFR-001 - pomiar `make load-barcode` po zmianie, cache TTL tylko aktywnych id jeśli p95 przekroczy próg. (Q3)
- **[risk]** Hostowany Supabase wystawia schemat `public` przez publiczne API danych; guarded revoke i RLS na `public.users` muszą być zachowane, inaczej tabela jest czytelna z anon key. Test DB z kroku 1 sprawdza, że gdy rola `anon` istnieje (lokalny obraz `supabase/postgres`), nie ma uprawnień do `public.users` ani do tabel danych. (Q4)
- **[risk]** Zmiana nazw zmiennych i sekretów: jeśli właściciel już utworzył `SUPABASE_*` w GitHub Secrets, workflow przestaną działać do czasu utworzenia `AUTH_*`. (Q2)
- **[risk]** Mobile obsługuje `ACCOUNT_DELETED` dziś tylko w sync; inny endpoint z tym kodem mógłby wywołać pętlę odświeżania tokenu - krok 8 to weryfikuje i testuje. (Q3)

## Tests
- Registry `Ensure` i middleware `userregistry` (nowy, powtórny, tombstone, wyścig, trasa publiczna, błąd bazy) w `apps/api/internal/platform/userregistry` - krok 2 (Q3)
- Adapter `sync` `Users` i testy sync na `public.users` - krok 3 (Q1)
- `account`: usunięcie ustawia `deleted_at`, wiersz zostaje, powtórka dokańcza - kroki 4-5 (Q1)
- `config_test.go`, `verifier_test.go` (audience, issuer opcjonalny), fabryka adaptera admin (nieznany provider) - krok 6 (Q2)
- Test Dart: `config_test.dart` z nowymi kluczami, fabryka `AuthGateway` (nieznany provider, `supabase`) - krok 8 (Q2)
- CI: migracje i testy Go DB na `postgres:17` - krok 9 (Q5)
- For the `test` stage: lokalnie rejestracja -> sync -> usunięcie konta -> stary token daje `ACCOUNT_DELETED` (cały stack `make up`); po wdrożeniu smoke test na hostowanym środowisku `test`; `make load-barcode` przed i po (NFR-001).

## Done when
- `make db-migrate` na zwykłym `postgres:17` kończy się sukcesem bez atrapy, a testy Go DB przechodzą
- W kodzie API i mobile nie ma `auth.users`, ról `anon`/`authenticated` poza guarded revoke ani importów `supabase_flutter` poza `auth/infrastructure`
- Nazwy zmiennych w kodzie, compose, Makefile, workflow i docs to `AUTH_*`
- `make lint`, `make test`, `make check-contract` zielone
- User action: jeśli sekrety `SUPABASE_*` już istnieją w GitHub, utwórz odpowiedniki `AUTH_*` (`AUTH_JWKS_URL`, `AUTH_ADMIN_URL`, `AUTH_ADMIN_KEY`, `AUTH_PROVIDER`, `AUTH_URL`, `AUTH_PUBLIC_KEY`) przed następnym uruchomieniem Deploy API i Build mobile
- User action: po zmianie lokalnych migracji uruchom `make db-reset`
