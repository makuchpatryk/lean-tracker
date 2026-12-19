# Security: 13-security-audit

## Round 1

Audited 2026-12-19 21:20 — scope: repo — workspace: feature/12-global-review — checks: secret scan (gitleaks: pass)

### Stack
- Languages and frameworks: Go 1.27 (`net/http`, oapi-codegen strict server, pgx, golang-jwt + keyfunc); Flutter/Dart (Riverpod, go_router, Drift, dio/retrofit, supabase_flutter).
- App type: mobile app (Android, iOS later), local-first, plus a JSON REST API; no browser UI.
- Runs on: Cloud Run (one instance, `--allow-unauthenticated`), Supabase (Postgres, Auth), GitHub Actions; APK in a public GitHub Release.
- Authentication: Supabase Auth (email + password, Google, Apple; PKCE); API checks ES256/RS256 JWT from the JWKS (`aud`, `exp`, UUID `sub`); session in `flutter_secure_storage`.
- Data stored in: Postgres (`users`, `user_settings`, `products`, `diary_entries`, `favorites`, `recents`, `meals`); Drift SQLite on the phone; secure storage (session).

Fix first: SEC1 Brak limitu danych per użytkownik w sync

### Medium
- [x] SEC1 Brak limitu danych per użytkownik w sync — apps/api/internal/sync/internal/application/push.go:62 -> fix-security-1.md
  - Area: 13 Business logic and abuse
  - Who: dowolna osoba z internetu z kontem (rejestracja otwarta, APK i repo publiczne; potwierdzone przez właściciela: to ryzyko)
  - Source: reachable
  - Issue: Push ogranicza tylko rozmiar jednej paczki (500 rekordów, 1 MB). Nie ma limitu liczby wierszy na użytkownika (wpisy, własne produkty, ulubione, posiłki) ani limitu częstotliwości wywołań. Baza to Supabase Free (500 MB, NFR-007); po przekroczeniu projekt przechodzi w tryb tylko do odczytu dla wszystkich.
  - Evidence: `if in.Total() > limits.SyncPushMax {` — jedyny limit; `EntriesStore.Put`, `OwnProductsStore.Put`, `FavoritesStore.Put` wstawiają nowe id bez sprawdzenia liczby wierszy użytkownika
  - Exploit: Zarejestrowany użytkownik wysyła w pętli `POST /v1/sync/push` z 500 nowymi UUID na paczkę (≈1 MB) i w ciągu godzin zapełnia bazę, blokując zapis wszystkim użytkownikom.
  - Expected: Pojedynczy użytkownik nie może zająć więcej niż ustalona część bazy ani wysyłać push bez ograniczenia częstotliwości; przekroczenie daje kod błędu z kontraktu, a limity mają jedno źródło prawdy (kontrakt / `kernel/limits`).
  - Why: Jedno konto może wyłączyć zapis (i sync) całej aplikacji oraz wymusić płatny plan.

- [x] SEC2 Globalny hamulec Open Food Facts do wyczerpania przez jednego użytkownika — apps/api/internal/products/internal/infrastructure/off_guard.go:20 -> fix-security-1.md
  - Area: 7 Backend and API
  - Who: dowolny zalogowany użytkownik (rejestracja otwarta)
  - Source: reachable
  - Issue: Hamulec (8 wyszukiwań/min, 80 kodów/min, 5 min pauzy po 429) i cache (2000 wpisów) są wspólne dla wszystkich użytkowników, a API nie ma limitu zapytań na użytkownika. Unikalne frazy ≥3 znaków omijają cache, zużywają budżet i wypychają z cache wpisy innych.
  - Evidence: `guardSearchesPerMinute = 8`, `guardCacheLimit = 2000`, `if !g.allow(&g.searches, guardSearchesPerMinute) {` (off_guard.go:75)
  - Exploit: Użytkownik wysyła co kilka sekund `GET /v1/products/search?q=<losowe 3+ znaki>`; wszyscy pozostali dostają stale `off_unavailable = true`, a seria zapytań może też wywołać 429 i 5-minutową pauzę.
  - Expected: Jeden użytkownik może zużyć tylko swoją część budżetu zapytań do Open Food Facts (i do API ogółem); po przekroczeniu dostaje odmowę lub wyniki bez OFF, a inni użytkownicy nadal mają wyniki OFF.
  - Why: Główna funkcja dodawania produktów (wyszukiwanie, skan) degraduje się dla wszystkich na żądanie jednej osoby.

- [x] SEC3 Ponowne uwierzytelnienie przed usunięciem konta egzekwowane tylko w kliencie — apps/api/internal/account/internal/transport/handler.go:29 -> fix-security-1.md
  - Area: 4 Authorization
  - Who: osoba z wykradzionym access tokenem (ważny do 1 h) albo zmodyfikowany klient
  - Source: PRD FR-016 (re-autentykacja przed usunięciem) — reguła tylko w `apps/mobile/lib/auth/infrastructure/supabase_auth_gateway.dart:226`
  - Issue: `DELETE /v1/account` przyjmuje każdy ważny token; serwer nie sprawdza, że użytkownik niedawno uwierzytelnił się ponownie (np. czas ostatniego logowania z tokena). Usunięcie jest nieodwracalne i usuwa też użytkownika w Auth.
  - Evidence: `err := h.deleter.Execute(ctx, userID)` — jedyny warunek to obecność `userID` z JWT
  - Exploit: Kto zdobędzie access token ofiary (log, proxy, zrzut pamięci, inny klient), wysyła `DELETE /v1/account` i trwale kasuje konto oraz wszystkie dane bez znajomości hasła.
  - Expected: Serwer odmawia usunięcia konta, jeśli token nie pochodzi ze świeżego logowania (w ustalonym oknie czasu), z kodem błędu z kontraktu; dokończenie przerwanego usuwania (konto już oznaczone jako usunięte) nadal działa.
  - Why: Nieodwracalna utrata danych z samego tokena; reguła FR-016 obchodzona przez każdy klient poza aplikacją.

- [x] SEC4 Akcje GitHub przypięte do tagów, nie do SHA — .github/workflows/build-mobile.yml:45 -> fix-security-1.md
  - Area: 11 Supply chain and CI/CD
  - Who: atakujący, który przejmie repozytorium lub tag akcji zewnętrznej
  - Source: reachable
  - Issue: Wszystkie akcje używają ruchomych tagów (`@v2`, `@v4`). `subosito/flutter-action@v2` (zewnętrzny autor) działa w jobie z `contents: write` i w tym samym jobie, w którym na dysk trafia keystore podpisujący; `google-github-actions/auth@v2` dostaje `GCP_SA_KEY`.
  - Evidence: `uses: subosito/flutter-action@v2` (build-mobile.yml:45), `uses: google-github-actions/auth@v2` + `credentials_json: ${{ secrets.GCP_SA_KEY }}` (deploy-api.yml:62-64, 79-81), `actions/checkout@v4`, `actions/cache@v4`, `actions/setup-java@v4`
  - Exploit: Przesunięty złośliwie tag akcji uruchamia kod w jobie, który kradnie keystore i hasła albo klucz konta GCP, albo podmienia APK w Release.
  - Expected: Każda akcja w `.github/workflows/` jest przypięta do pełnego SHA commita (z komentarzem wersji), a jej aktualizacje przechodzą przez przegląd.
  - Why: Utrata klucza podpisu = użytkownicy muszą odinstalować aplikację; utrata klucza GCP = przejęcie API.

- [x] SEC5 Brak skanowania zależności i bota aktualizacji — .github/workflows/ci.yml:16 -> fix-security-1.md
  - Area: 11 Supply chain and CI/CD
  - Who: atakujący wykorzystujący znaną podatność w zależności Go lub Dart
  - Source: reachable
  - Issue: CI uruchamia kontrakt, gitleaks, lint i testy, ale żadnego audytu podatności zależności (`govulncheck`, `osv-scanner`); w repo nie ma `.github/dependabot.yml` ani innego bota. Lockfile'i (`go.sum`, `pubspec.lock`) są w repo.
  - Evidence: joby `contract`, `secrets`, `lint`, `test`, `test-db` w ci.yml; brak pliku `.github/dependabot.yml`
  - Exploit: Podatność w np. pgx, golang-jwt, dio lub supabase_flutter zostaje opublikowana i nikt się o niej nie dowiaduje, dopóki ktoś jej nie użyje.
  - Expected: CI wykrywa znane podatności w zależnościach Go (API) i Dart (aplikacja) i blokuje merge przy podatności na osiągalnej ścieżce; aktualizacje zależności, akcji i obrazów są proponowane automatycznie.
  - Why: Znane CVE w zależnościach zostają w produkcji bez sygnału.

### Nice to have
- SEC6 Android backup obejmuje niezaszyfrowaną bazę Drift — apps/mobile/android/app/src/main/AndroidManifest.xml:11 (not selected)
  - Area: 9 Client apps
  - Who: osoba z dostępem do kopii zapasowej Google lub do transferu urządzenie-urządzenie
  - Source: reachable; polityka prywatności mówi, że przypomnienia są „only on your phone”
  - Issue: Brak `android:allowBackup` / `dataExtractionRules` — domyślny Auto Backup kopiuje bazę SQLite (dziennik, cele, przypomnienia) na Google Drive i przy transferze; baza nie jest szyfrowana. Plik secure storage też trafia do kopii, choć klucz z Keystore nie, co po przywróceniu psuje sesję.
  - Evidence: `<application android:label="Lean Tracker" android:name="${applicationName}" android:icon="@mipmap/ic_launcher">`
  - Exploit: Dane dietetyczne trafiają do chmury poza kontrolą aplikacji i wracają na nowe urządzenie mimo wylogowania na starym.
  - Expected: Zakres kopii zapasowej aplikacji jest jawnie zdefiniowany (baza i secure storage wyłączone albo świadomie opisane w polityce prywatności).
  - Why: Rozjazd z polityką prywatności; dane zdrowotne poza zapowiedzianym miejscem.

- SEC7 `iss` tokena nie jest sprawdzany na hostingu — .github/workflows/deploy-api.yml:90 (not selected)
  - Area: 3 Authentication and sessions
  - Who: brak znanej ścieżki dziś (JWKS jest per projekt)
  - Source: deploy.md, "Changing the auth provider": `AUTH_ISSUER` (recommended)
  - Issue: Workflow nie przekazuje `AUTH_ISSUER`, więc weryfikator pomija `iss`.
  - Evidence: env kroku deploy: `AUTH_AUDIENCE: ${{ secrets.AUTH_AUDIENCE }}` bez `AUTH_ISSUER`
  - Exploit: Brak dziś; przy wspólnym JWKS kilku projektów/środowisk token z innego mógłby przejść.
  - Expected: Hostowane API wymaga `iss` równego adresowi Auth projektu.
  - Why: Obrona w głąb przed pomyleniem tokenów między środowiskami.

- SEC8 Długowieczny klucz JSON konta serwisowego GCP — .github/workflows/deploy-api.yml:64 (not selected)
  - Area: 11 Supply chain and CI/CD
  - Who: ktoś, kto wykradnie sekret `GCP_SA_KEY`
  - Source: reachable
  - Issue: Deploy loguje się kluczem JSON, który nie wygasa, zamiast federacji tożsamości (OIDC GitHub → GCP).
  - Evidence: `credentials_json: ${{ secrets.GCP_SA_KEY }}`
  - Exploit: Wyciek klucza daje trwały dostęp Cloud Run Admin / Artifact Registry Writer do czasu ręcznej rotacji.
  - Expected: Deploy uzyskuje krótkotrwałe poświadczenia powiązane z repozytorium i gałęzią `main`; brak statycznego klucza.
  - Why: Mniejsza szkoda po wycieku, brak konieczności rotacji.

- SEC9 Lokalny compose wystawia Postgres z domyślnym hasłem na wszystkie interfejsy — compose.yaml:6 (not selected)
  - Area: 10 Infrastructure and config
  - Who: osoba w tej samej sieci Wi-Fi co komputer dewelopera
  - Source: reachable
  - Issue: Port bazy (i API) jest publikowany bez `127.0.0.1:`, a hasło to `postgres` (`.env.example`); gateway Auth i Mailpit są już ograniczone do localhost.
  - Evidence: `ports: ["${DB_HOST_PORT:-54322}:5432"]`
  - Exploit: Ktoś w sieci kawiarni łączy się z lokalną bazą i czyta lub zmienia dane testowe.
  - Expected: Lokalna baza słucha tylko na localhost; API jest wystawione w sieci tylko wtedy, gdy wymaga tego test na telefonie przez Wi-Fi.
  - Why: Lokalne dane testowe (czasem prawdziwe) dostępne w sieci.

- SEC10 Fraza wyszukiwania w logach żądań Cloud Run — apps/api/internal/products/internal/transport/handler.go:31 (not selected)
  - Area: 2 Data leaks and privacy
  - Who: osoba z dostępem do logów GCP
  - Source: docs/privacy-policy.md, "What data the app handles" (logi: „IP address, time”)
  - Issue: Wyszukiwanie to `GET /v1/products/search?q=...`, a kod kreskowy jest w ścieżce; Cloud Run zapisuje pełny URL w logach żądań razem z IP. Kod API świadomie nie loguje frazy, ale platforma tak.
  - Evidence: `func (h *Handler) SearchProducts(ctx context.Context, request openapi.SearchProductsRequestObject)` — `q` z query string
  - Exploit: Brak ataku; to rozjazd z polityką prywatności.
  - Expected: Polityka prywatności opisuje, że logi hostingu zawierają adres żądania z frazą/kodem, albo fraza nie trafia do URL.
  - Why: Polityka prywatności ma odpowiadać rzeczywistości przed publikacją w sklepach.

- SEC11 Obrazy Dockera przypięte do tagu, nie digestu — apps/api/Dockerfile:2 (not selected)
  - Area: 10 Infrastructure and config
  - Who: atakujący, który podmieni tag w rejestrze
  - Source: reachable
  - Issue: `golang:1.27.4-bookworm` i `gcr.io/distroless/static-debian12:nonroot` (oraz obrazy narzędzi w `Makefile`) są pinowane tagiem.
  - Evidence: `FROM gcr.io/distroless/static-debian12:nonroot`
  - Exploit: Podmieniony tag trafia do obrazu API przy następnym buildzie.
  - Expected: Obrazy bazowe i narzędziowe przypięte digestem i aktualizowane przez bota.
  - Why: Powtarzalne i weryfikowalne buildy.

### Area table
| Area | Applies | Result |
| --- | --- | --- |
| 1 Secrets and env | Applies | OK, tylko `*.example` śledzone, `.gitignore` pokrywa klucze, gitleaks na 109 commitach czysty, config nigdy nie loguje wartości |
| 2 Data leaks and privacy | Applies | 1 finding (SEC10); OK, brak `select *`, produkty współdzielone bez `owner_id`, błędy bez szczegółów |
| 3 Authentication and sessions | Applies | 1 finding (SEC7); OK, ES256/RS256 przypięte, `exp`/`aud` wymagane, sesja w secure storage, PKCE |
| 4 Authorization | Applies | 1 finding (SEC3); OK, każde zapytanie filtruje po `user_id` z JWT, upserty nie nadpisują cudzych wierszy (FORBIDDEN) |
| 5 Input validation and injection | Applies | OK, SQL tylko z parametrami, `escapeLike`, walidacja limitów, UUID w ścieżce admina, `url.PathEscape` |
| 6 Frontend | N/A (no browser UI) | |
| 7 Backend and API | Applies | 1 finding (SEC2); OK, timeouty serwera, limit body push, JSON błędów bez wnętrza, health bez danych |
| 8 Transport and cryptography | Applies | OK, release Android bez cleartext, iOS ATS tylko lokalnie, HTTPS do OFF i Auth |
| 9 Client apps | Applies | 1 finding (SEC6); OK, tylko klucz anon i URL w APK, deep link chroniony PKCE, odbiorniki nieeksportowane |
| 10 Infrastructure and config | Applies | 2 findings (SEC9, SEC11); OK, distroless nonroot, jedna instancja |
| 11 Supply chain and CI/CD | Applies | 3 findings (SEC4, SEC5, SEC8); OK, `permissions: contents: read`, brak `pull_request_target`, brak `${{ github.event.* }}` w `run:` |
| 12 Logging, monitoring and incident response | Applies | OK, brak logów tokenów/e-maili/fraz w kodzie; rotacja sekretów opisana w deploy.md |
| 13 Business logic and abuse | Applies | 1 finding (SEC1); OK, znaczniki czasu przycinane do czasu serwera, LWW po stronie serwera, blokada advisory per użytkownik |
| 14 Accepted risk | Applies | 4 pozycje, potwierdzone w kodzie |

### Not verifiable from the repo
- Supabase → Authentication → Sign In / Providers: anonimowe logowanie wyłączone (dałoby tokeny z `aud = authenticated`, które API przyjmie), potwierdzanie e-maila włączone, minimalna długość hasła 8 (aplikacja wymaga 8, domyślnie Supabase 6), ochrona przed wyciekniętymi hasłami.
- Supabase → Authentication → Rate Limits: limity logowania, rejestracji i resetu hasła.
- Supabase → Authentication → URL Configuration: Redirect URLs zawierają tylko `io.github.makuchpatryk.leantracker://auth-callback`.
- Supabase → JWT Keys: projekt podpisuje tokeny kluczem asymetrycznym (ES256/RS256), nie legacy HS256.
- Supabase → Database: RLS i `revoke` z migracji zastosowane na hostowanej bazie (Security Advisor bez ostrzeżeń dla `public`), wymuszone SSL.
- GitHub → Settings → Branches: wymagane checki `contract`, `secrets`, `lint`, `test`, `test-db` na `main`; Settings → Actions: tylko dozwolone akcje.
- GCP IAM: konto deploy ma tylko `Cloud Run Admin`, `Artifact Registry Writer`, `Service Account User`; repozytorium Artifact Registry nie jest publiczne; konto runtime Cloud Run bez szerokich ról.

### Accepted risks
- `AUTH_ADMIN_KEY` i `DATABASE_URL` jako zwykłe zmienne środowiska Cloud Run, nie Secret Manager (rozjazd ze sformułowaniem NFR-004) — zaakceptowane przez właściciela: jeden właściciel projektu GCP.
- API łączy się rolą `postgres`, która omija RLS; izolacja opiera się na filtrze `user_id` z JWT (PRD D-62) — potwierdzone we wszystkich store'ach sync i w repozytorium produktów.
- Produkty współdzielone (BR-009) są widoczne dla wszystkich użytkowników, więc każdy może opublikować nazwę i wartości odżywcze widoczne w wynikach innych — z założenia.
- Klucz anon Supabase i URL API w publicznym APK — publiczne z założenia (NFR-004, deploy.md).

### Not covered
- Audyt podatności zależności (govulncheck, osv-scanner niezainstalowane), analiza statyczna (semgrep, gosec), skan kontenera/IaC (trivy, hadolint).
- Testy nie uruchomione (reguła użytkownika: testy ręczne na telefonie).
- Kod generowany (`apps/api/internal/gen`, `apps/mobile/lib/gen`, `*.drift.dart`), `docs/design.html`, zawartość lockfile'i.
- Build iOS i jego podpisywanie (TestFlight odłożony).

Verdict: changes requested (5 items)
