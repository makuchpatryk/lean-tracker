# Obserwowalność API

## Goal
Z logów API da się ustalić, który request padł, na jakiej trasie, u którego konta i z jakim błędem, a o niedostępności API i błędach 5xx przychodzi mail. Etap 3 (OpenTelemetry) jest poza zakresem.

## Approach
- **[decision]** Logi requestu wiąże trace z Cloud Run (`traceparent` / `X-Cloud-Trace-Context`) zapisany w polu `logging.googleapis.com/trace` - Logs Explorer grupuje po nim logi. Rejected: sam `request_id`. (Q1)
- **[decision]** Logi requestu i access log mają UUID konta (`user_id`), bez emaila. Rejected: brak identyfikatora. (Q2)
- **[decision]** Log requestu Cloud Run dla `/v1/products/` jest wykluczony z Cloud Logging, bo URL ma frazę wyszukiwania i kod kreskowy; zostaje access log ze wzorcem trasy. Rejected: opis w polityce, przeniesienie frazy z URL. (Q3)
- **[decision]** Konfiguracja GCP to skrypt w `scripts/` i target w `Makefile`, uruchamiany ręcznie. Rejected: sam opis w `deploy.md`. (Q4)
- **[decision]** Dwa alerty mailowe: health nie odpowiada i błędy 5xx. Rejected: dodatkowo p95 i zależności. (Q5)
- **[fit]** Nowy pakiet `platform/observability`, budowany w `cmd/api`, tylko stdlib i `kernel/requestuser`. Moduły bez zmian: ich `slog.*Context` dostaje pola przez handler. (Q1)
- **[trade-off]** Błędy bazy logowane pełnym tekstem, nie samym SQLSTATE - łatwiejsze debugowanie. (Q6)
- **[docs to update]** `architecture.md`: lista `platform/` (katalogi i "Shared building blocks"), nowe AD23 o logach i trace (Q1)
- **[docs to update]** `privacy-policy.md` (PL i EN): logi zawierają identyfikator konta, do 30 dni, także po usunięciu konta (Q2)
- **[docs to update]** `deploy.md`: zmienne `GCP_PROJECT_ID` i `APP_VERSION` w Cloud Run, skrypt obserwowalności, filtr logów, alerty, gdzie czytać logi (Q3, Q4, Q5)

## Steps
1. [x] `apps/api/platform/observability/logging.go` + testy: handler `slog` nad `JSONHandler` - `level` jako `severity` (`WARN` -> `WARNING`), `msg` jako `message`, z kontekstu requestu trace (`logging.googleapis.com/trace` = `projects/<id>/traces/<trace>`, bez ID projektu lub nagłówka samo `trace_id`) i `user_id`; `WithAttrs` / `WithGroup` zachowują opakowanie.
2. [x] `apps/api/platform/observability/middleware.go` + testy: trace ID z nagłówka (walidowane 32 znaki hex) albo losowe; recorder statusu z `Unwrap`; recovery (stack w logu, 500 `INTERNAL_ERROR`, `http.ErrAbortHandler` dalej w panice); jeden log na request: `method`, `route`, `status`, `duration_ms`, `user_id`, `ERROR` dla 5xx; `RecordUser` przepisuje id z `requestuser` do danych requestu.
3. [x] `apps/api/platform/httpapi/router.go` + `router_test.go`: access log jako najbardziej zewnętrzna warstwa `NewHandler`, `route` z `mux.Handler(r)` (wzorzec, dla nieznanej ścieżki `unmatched`), `RecordUser` między `jwtauth` a `userregistry`; test, że w logu nie ma query stringa, kodu kreskowego ani tokenu.
4. [x] `apps/api/platform/config/config.go` + `config_test.go`, `.env.example`: opcjonalne `GCP_PROJECT_ID` i `APP_VERSION`.
5. [x] `apps/api/cmd/api/main.go`: nowy handler logów od startu, po `config.Load` z ID projektu i atrybutem `version`.
6. [x] `.github/workflows/deploy-api.yml`: do env Cloud Run `GCP_PROJECT_ID` (`vars.GCP_PROJECT_ID`) i `APP_VERSION` (`inputs.image_tag || github.sha`).
7. [x] `scripts/gcp-observability.sh` + target `make gcp-observability`: parametry z env (`GCP_PROJECT_ID`, `GCP_REGION`, `CLOUD_RUN_SERVICE`, `ALERT_EMAIL`), można uruchomić ponownie bez duplikatów; wykluczenie w sinku `_Default` (log `run.googleapis.com/requests` tej usługi z URL zawierającym `/v1/products/`), kanał email, uptime check `/v1/health` co 15 min, alerty: uptime i `request_count` z klasą `5xx`.
8. [x] Docs: `.ai-flow/docs/architecture.md`, `deploy.md`, `privacy-policy.md` jak w Approach.

## Edge cases and risks
- Lokalnie brak nagłówka i ID projektu -> losowe `trace_id`, API działa jak dotąd. (Q1)
- Panika po wysłaniu nagłówków -> tylko log, bez drugiej odpowiedzi. (Q1)
- Request odrzucony przed rozpoznaniem konta (401, trasa publiczna) -> log bez `user_id`. (Q2)
- Opakowany `ResponseWriter` nie przekazuje `MaxBytesReader` sygnału zamknięcia połączenia -> limit body nadal działa (400), serwer sam kończy z resztą body. (Q1)
- **[risk]** Pełny tekst błędu Postgresa może zawierać wartość wpisaną przez użytkownika, obok `user_id`, wbrew zasadzie "never log diary contents" z `code-quality.md` - przyjęte, logi żyją 30 dni. (Q6)
- **[risk]** Źle napisany filtr po cichu nie działa -> sprawdzenie w "Done when". (Q3)
- **[risk]** Logi sprzed włączenia filtra zostają do końca retencji (30 dni). (Q3)
- **[risk]** Uptime check budzi instancję (`min 0`) co 15 min z każdego regionu sprawdzającego - w darmowym limicie; przerwa w działaniu może zostać wykryta z opóźnieniem. (Q5)
- **[risk]** Alerty z metryk mają być płatne od 2027-09-01 (ok. 0,35 USD miesięcznie za alert 5xx). (Q5)

## Tests
- Handler logów: severity, message, trace, `user_id` w `platform/observability` - krok 1 (Q1, Q2)
- Middleware: status, czas, panika, `ErrAbortHandler`, zły nagłówek trace w `platform/observability` - krok 2 (Q1)
- Router: wzorzec trasy, `user_id` po autoryzacji, brak query i kodu w logu w `platform/httpapi/router_test.go` - krok 3 (Q2, Q3)
- Config: opcjonalne zmienne w `platform/config/config_test.go` - krok 4 (Q1)
- `make test-go` i `make lint` czyste.
- For the `test` stage: po deployu request z błędem widoczny w Logs Explorer razem z logiem requestu po trace.

## Done when
- Każdy request daje jeden access log z trasą, statusem i czasem; logi z requestu mają wspólny trace i `user_id`, jeśli konto znane.
- Panika kończy się odpowiedzią 500 `INTERNAL_ERROR` i logiem `ERROR` ze stackiem.
- `make test-go` i `make lint` przechodzą.
- User action: `make gcp-observability` z własnym `gcloud` (włączone Monitoring API), potem **Deploy API**.
- User action: po deployu wyszukać produkt i sprawdzić, że w Logs Explorer nie ma logu requestu z `/v1/products/`; potwierdzić mail z alertu testowego.
- User action: opublikować zaktualizowaną politykę prywatności.
