# Podbicie wersji zależności

## Goal
Podbić zależności Go i Dart, obrazy w compose i narzędzia w Makefile do nowszych wersji w obecnych liniach major (stan z 2026-12-23) i objąć Dependabotem compose oraz Gradle.

## Approach
- **[decision]** Zakres: tylko wersje minor/patch - mniejsze ryzyko. Rejected: podbijanie majorów (akcje GitHub, swagger_parser 2, k6 2, redis 8, Postgres 18, distroless debian13). (Q1)
- **[decision]** Flutter zostaje na 3.44.0 - obraz `ghcr.io/cirruslabs/flutter` kończy się na tym tagu. Rejected: własny Dockerfile, inny obraz. (Q4)
- **[decision]** Gradle, AGP i Kotlin zostają - są sparowane z Flutterem, a CI nie buduje APK. (Q7)
- **[decision]** `drift`, `drift_dev`, `drift_flutter` podbijane w osobnym commicie, bo zmieniają natywną bibliotekę bazy (`sqlite3` 3.x). (Q6)
- **[decision]** Podbicia z PR #62 (`go_router`) i #63 (`flutter_local_notifications`) wchodzą do commita mobile. (Q5)
- **[decision]** Gdy podbicie coś psuje, dostosowujemy kod do nowej wersji. Rejected: cofnięcie pakietu. (Q8)
- **[fit]** Commity po obszarach: API, mobile, drift, obrazy i narzędzia, Dependabot z dokumentacją. Wersje narzędzi mają jedno źródło w root `Makefile` (code-quality.md). (Q2)
- **[docs to update]** `.ai-flow/docs/deploy.md`, "Dependency scan and updates": nowe ekosystemy Dependabota i ręczne przenoszenie obrazu `supabase/postgres` z `compose.yaml` do `PSQL_IMAGE`; `.ai-flow/docs/architecture.md`, AD18: to samo zdanie o Dependabocie. (Q3)

## Steps
1. [x] API: w `apps/api/go.mod`/`go.sum` podbij `kin-openapi` 0.154.0, `golang-jwt/jwt/v5` 5.4.0, `oapi-codegen/runtime` 1.10.0 (`go get` i `go mod tidy` w `GO_IMAGE`); `make gen-go`, popraw ewentualne błędy kompilacji. `go 1.27.0` i obraz Go bez zmian.
2. [x] Mobile: w `apps/mobile/pubspec.lock` (i w `pubspec.yaml`, jeśli constraint tego wymaga) podbij `go_router` 18.2.1, `flutter_local_notifications` 23.2.0, `supabase_flutter` 2.18.6, `mobile_scanner` 7.5.1, `retrofit_generator` 10.3.4, wyłącznie w `FLUTTER_IMAGE`; `make gen-dart`. `intl`, `build_runner`, `swagger_parser` bez zmian.
3. [x] drift: w `apps/mobile/pubspec.yaml` ustaw `drift: ^2.36.0`, `drift_dev: ^2.36.0`, `drift_flutter: ^0.3.1`; przeczytaj changelogi i potwierdź, że `driftDatabase(name: 'lean_tracker')` w `lib/app/database.dart` otwiera ten sam plik co dotąd; `make gen-dart`; popraw kod i testy, które przestały się analizować. `schemaVersion` zostaje 6.
4. [x] `Makefile`: `GOLANGCI_IMAGE` v2.16.0, `OSV_SCANNER_IMAGE` v2.8.1, `K6_IMAGE` 1.8.3, `CURL_IMAGE` 8.24.0, `PORTABLE_PG_IMAGE` postgres:17.12, `PSQL_IMAGE` supabase/postgres:17.12.0.012.
5. [x] `compose.yaml`: `supabase/postgres` 17.12.0.012 (identycznie jak `PSQL_IMAGE`), `redis` 7.4.12-alpine, `supabase/auth` v2.200.0, `nginx` 1.30.9-alpine, `axllent/mailpit` v1.35.1.
6. [x] `.github/dependabot.yml`: dodaj `docker-compose` (katalog `/`) i `gradle` (`/apps/mobile/android`), oba co tydzień z ignorowaniem majorów; w `gradle` dodatkowo ignoruj `com.android.application`, `org.jetbrains.kotlin.android` i `gradle-wrapper`.
7. [x] Zaktualizuj `.ai-flow/docs/deploy.md` i `.ai-flow/docs/architecture.md` (patrz "docs to update").
8. [ ] Weryfikacja: `make lint`, `make types`, `make check-contract`, `make test-go`, `make up`, `make db-migrate`, `make test-go-db`, `make test-migrate-remote`, `make test-portable-schema`, `make vuln`; `docker run` z `--version` dla nowych obrazów k6 i curl. Testów Dart nie uruchamiaj lokalnie.

## Edge cases and risks
- **[risk]** `sqlite3` 3.x zmienia sposób dostarczania natywnej biblioteki; po aktualizacji aplikacja mogłaby nie otworzyć istniejących danych - test instalacji na wierzch starej wersji przed merge. (Q6)
- **[risk]** Nowy obraz `supabase/postgres` może nie wstać na starym lokalnym wolumenie - wtedy `make db-reset`, który kasuje lokalne dane, więc tylko po Twojej zgodzie. (Q1)
- Nowa wersja `golangci-lint` zgłasza nowe problemy -> poprawić kod. (Q8)
- `sqlite3` 3.x pobiera bibliotekę w czasie builda i testów -> build i CI potrzebują sieci; sprawdzić job `test` w CI. (Q6)
- **[risk]** `make load-barcode` i `make cold-start` działają na środowisku hostowanym, więc nowe obrazy k6 i curl sprawdzamy tylko przez `--version`. (Q1)

## Tests
- Bez nowych testów; obecne testy Go i migracji obejmują kroki 1, 4 i 5 (Q8)
- Testy Dart uruchamia CI na PR (kroki 2 i 3); lokalnie testujesz ręcznie na telefonie (Q6)
- For the `test` stage: aktualizacja APK na telefonie z istniejącymi danymi (drift)

## Done when
- Wersje w `go.mod`, `pubspec.lock`, `Makefile` i `compose.yaml` zgadzają się z krokami 1-5.
- Weryfikacja z kroku 8 przechodzi, a CI na PR jest zielone.
- `dependabot.yml` ma ekosystemy `docker-compose` i `gradle`.
- User action: `make phone` na telefonie z istniejącymi danymi przed merge; dziennik, produkty i posiłki są na miejscu, przypomnienia i skaner działają.
