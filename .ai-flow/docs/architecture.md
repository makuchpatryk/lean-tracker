# Architecture

**Based on:** [PRD](prd.md) §18.1 | **Code rules:** [code-quality.md](code-quality.md)

This document says how the code is structured and which way dependencies point. Product rules (BR-, FR-, NFR-) live in the PRD, code rules in code-quality.md.

## Principles

### Clean Architecture

The code is organised in rings. The inner rings hold what the app *is* (business rules); the outer rings hold *how* it talks to the world (UI, database, network, frameworks).

```
        ┌──────────────────────────────────────────────┐
        │  presentation / transport   infrastructure   │  frameworks, UI, HTTP, DB, plugins
        │     ┌────────────────────────────────────┐   │
        │     │            application             │   │  use cases
        │     │     ┌──────────────────────┐       │   │
        │     │     │        domain        │       │   │  entities, rules, ports
        │     │     └──────────────────────┘       │   │
        │     └────────────────────────────────────┘   │
        └──────────────────────────────────────────────┘
                 dependencies point inward only
```

- **Dependency rule.** Source code depends only inward. `domain` knows nothing about `application`; neither knows about Flutter, Drift, Postgres, HTTP or plugins.
- **Business rules are independent** of the UI, the database, frameworks and external services. They can be tested alone.
- **Frameworks are details.** Flutter, Drift, `net/http`, pgx and Supabase are plugged in at the edge and can be replaced without touching a rule.
- **Screaming architecture.** Folder names say what the app does (`diary`, `products`), not which framework it uses.

### Ports and adapters (hexagonal)

- A **port** is an interface the inner layers declare for what they need (`EntryRepository`, `ProductLookup`, `Clock`).
- An **adapter** in `infrastructure` implements a port with real technology (Drift DAO, SQL repository, HTTP client).
- Inner code calls the port; the adapter is chosen in the composition root. This is the **Dependency Inversion Principle** applied to the whole app.

### Modular monolith per application

- Code is grouped first by **business capability** (module), then by layer. A module is a vertical slice with its own `domain`, `application`, `infrastructure` and `presentation`/`transport`.
- A module exposes **one public entry point**; everything else is private to it.
- **High cohesion, low coupling:** what changes together lives together; modules know as little about each other as possible.

### Composition root

- Each application has one place that creates concrete classes and wires them (`lib/app/`, `cmd/api/`).
- Modules receive dependencies through constructors. No service locator, no global singletons inside modules.

### Independent applications, shared contract

- `apps/mobile`, `apps/api` and the future `apps/web` share no code.
- The contract is owned by the API (`apps/api/openapi.yaml`); the mobile app keeps a committed copy (`apps/mobile/openapi.yaml`) that `make check-contract` keeps byte-identical. Clients are generated from it and never edited by hand.
- **Contract first:** a change that crosses applications starts in the contract.

### Tested

- Every business rule is unit-tested without network, database or UI framework.

## Stack

| Part | Technology | Role |
| --- | --- | --- |
| Mobile app (`apps/mobile`) | Flutter, Dart | UI and the offline-first client |
| Mobile state and routing | Riverpod, `go_router` | Providers declared in `app/`; routing in `app/` (AD9) |
| Device storage | Drift (SQLite) | Local database; each module owns its tables (AD12) |
| Mobile auth client | generated API client (`dio`), `flutter_secure_storage`, `app_links`, `url_launcher` | Signs in through the API's `/v1/auth/*` (AD22): `ApiAuthGateway` keeps the session in the secure storage and refreshes it, `app_links` brings the sign-in links back, `url_launcher` opens the Google or Apple page; used only in `auth/infrastructure` |
| Mobile reminders | `flutter_local_notifications`, `timezone`, `flutter_timezone` | Daily local notifications and the device time zone; used only in `reminders/infrastructure` behind the `ReminderScheduler` port (AD17) |
| Barcode scan | `mobile_scanner`, `app_settings` | Camera scan and the link to system settings; used only in `infrastructure`, screens get them through builder providers set in `app/` |
| API (`apps/api`) | Go, `net/http` | HTTP server; module `transport` implements the generated server interface |
| API data access | pgx, SQL migrations | Postgres access from `infrastructure` repositories; `pg_trgm` trigram index for name search; migrations are forward-only |
| Database and auth (server) | Postgres (any: `supabase/postgres` locally and hosted, plain `postgres:17` in CI), Supabase Auth (GoTrue) as the auth provider | Server data; users anchored in the API's own `public.users`; the provider is configured by `AUTH_*` and reached through adapters: the JWKS verifies tokens, the sign-in API (secret key, env only) serves the `auth` module (AD22), the admin API (admin key, env only) deletes a user in `account` (AD17, AD19); local copies run from `compose.yaml` |
| Contract | OpenAPI (`apps/api/openapi.yaml`) | Wire contract; Go server stubs and the Dart client are generated from it |
| Tooling | Makefile, Docker-run toolchain, `golangci-lint` | `make gen`, `make lint`, `make test`, local database and API |
| CI/CD | GitHub Actions (`.github/workflows`), Dependabot config (`.github/dependabot.yml`, version updates off) | `ci.yml` on every push and pull request (contract, secret scan, dependency scan, lint, tests); manual `deploy-api.yml` and `build-mobile.yml`; every action pinned to a commit SHA; steps, secrets and rollback in [deploy.md](deploy.md) (AD18) |
| Secret scan | `gitleaks` (pinned image, `make secret-scan`) | Whole git history, config `.gitleaks.toml` |
| Dependency scan | `govulncheck` (Go), `osv-scanner` (`pubspec.lock`), pinned versions, `make vuln` | Known vulnerabilities in the dependencies; CI job `vuln` (AD18) |
| Rate limits | Redis (go-redis client; Upstash hosted, the `redis` service of `compose.yaml` locally) | Counters shared by every instance: sync pushes per user, the Open Food Facts budget per user, its global brake and pause, sign-in attempts per account and address; also the started sign-ins (PKCE) for 10 minutes; reached through the `platform/ratelimit` adapter and a small port declared by each consumer (AD13, AD16, AD22) |
| Hosted migrations | `scripts/migrate-remote.sh` (psql), table `public.schema_migrations` | Applies `apps/api/db/migrations` to the hosted database, skipping applied files; run by `deploy-api.yml` and `make db-migrate-remote` |
| Hosting | Cloud Run (API, one instance: `--max-instances 1`), Artifact Registry (images), Supabase (database, auth), Upstash (Redis, EU region) | One `test` environment; TestFlight and Google Play internal testing for the app |

## Directory layout

```
apps/mobile/                      Flutter application
  openapi.yaml                    committed copy of the API contract (make sync-contract; checked by make check-contract)
  env/example.json                build-time config template (`--dart-define-from-file=env/local.json`, git-ignored)
  assets/fonts/                   Nunito variable font and its OFL license
  lib/main.dart                   entry point; calls app/ only
  lib/app/                        composition root (wiring, router, database, sync registration); `database.dart` composes the one Drift `AppDatabase`
  lib/kernel/                     framework-free primitives
  lib/network/                    Dio helpers the API adapters share (`isOffline`, the mark of a request without a token); imported only by `infrastructure` and `app/`
  lib/ui/                         theme, design tokens, shared widgets (fields, buttons, mascot)
  lib/l10n/                       ARB files (EN, PL) and the generated localizations (committed)
  lib/kernel/limits/              rule values mirrored from the contract
  lib/gen/                        generated API client (never edited; `make gen-dart`)
  build.yaml                      Drift modular generation; each `*.drift.dart` beside its table or database file is committed and never edited
  lib/<module>/<module>.dart      the module's only public file
  lib/<module>/domain/
  lib/<module>/application/
  lib/<module>/infrastructure/
  lib/<module>/presentation/
  lib/sync/                       generic sync: `SyncSource` port, sync cycle and engine, indicator and Settings section; imports no feature module (AD4, AD16)
  test/<module>/                  mirrors lib/<module>/
apps/api/                         Go application
  openapi.yaml                    the contract between applications (owned here; contract first)
  db/migrations/                  SQL migrations (forward-only)
  cmd/api/main.go                 composition root
  cmd/devjwk/                     dev tool: writes the local Auth signing key (`make auth-keys`)
  modules/<module>/module.go      the module's entry: its only public package (facade), same file name in every module
  modules/<module>/domain/
  modules/<module>/application/
  modules/<module>/infrastructure/
  modules/<module>/transport/
  modules/sync/                   generic sync: transport, push/pull/entries use cases, last-writer-wins rules; the collection owners (`diary`, `products`, `settings`) implement its `Store` port; `diary` owns the `entries` and `meals` collections
  platform/                       technical services (config, database pool, JWT verifier, user registry, rate limiter, HTTP server, `observability`: log handler, access log and panic recovery)
  kernel/                         framework-free primitives (`requestuser`: user id in `context`; `clock`; `limits`; `userlock`: the SQL of the per-user lock shared by `sync` and `account`)
  gen/openapi/                    generated server interface and models (never edited; `make gen-go`)
scripts/                          operations scripts run by `make` and the workflows: hosted migration runner (and its test), application id guard, load and cold-start measurements, logs and alerts in Google Cloud (outside application code)
.ai-flow/docs/privacy-policy.md   privacy policy (PL and EN) that the owner publishes for the store listings
.github/workflows/                ci.yml, deploy-api.yml, build-mobile.yml (actions pinned to SHAs); .github/dependabot.yml
Makefile                          Docker-run toolchain: gen, lint, test, local database
compose.yaml                      local Postgres (`supabase/postgres`), local Redis (bound to localhost), local Supabase Auth with an nginx gateway that serves GoTrue under `/auth/v1` like a hosted project (profile `auth`), and the API image (profile `app`)
apps/web/                         reserved for post-MVP; not created now
.ai-flow/                         AI Flow documents (`docs/`) and tasks (`tasks/`)
```

New code goes into the module that owns the capability, then into the layer that fits it. The project is a monorepo split by feature module first and by layer second. Tests live beside each app (`apps/mobile/test/<module>/` mirrors `lib/<module>/`).

### Modules

PRD 18.1 names nine capabilities. A module exists in an application only where that application has behavior for it (AD2):

| Module | Mobile | API |
| --- | --- | --- |
| `auth` | yes | yes (sign-up, sign-in, social sign-in, reset, refresh, sign-out; AD22) |
| `settings` | yes | yes (goals store for sync) |
| `products` | yes | yes (search, barcode; own products, favorites, recents for sync) |
| `diary` | yes | yes (entries and meals stores for sync) |
| `summary` | yes | no |
| `reminders` | yes | no |
| `sync` | yes | yes |
| `account` | yes | yes |

`favorites_recents` is not a module: favorites and recents live in `products` on mobile, next to the tables, the snapshot codec and the search that M4 put there (AD14); on the API they are sync stores of `products` (AD16).

### Shared building blocks

- `kernel` — small framework-free primitives (`Result`, `Clock`, `Uuid`, `LocalDate`, rule values). No business rule of any module.
- `ui/` (mobile) — theme, shared widgets, localization. Used by `presentation` and `app/` only.
- `network/` (mobile) — how a `DioException` is read (no connection or a timeout against any answer; a request that had no token). Each adapter maps that to its own result type. Used by `infrastructure`, and by `app/`, which marks the requests.
- `platform/` (API) — technical services (config, database pool, JWT verifier, user registry, rate limiter, HTTP server, observability). Built in `cmd/api` and passed into modules; modules never import it.

## Dependency rules

| Layer | Holds | May depend on | Must not depend on |
| --- | --- | --- | --- |
| `domain` | Entities, value objects, business rules, ports | standard library, `kernel` | any other layer, any framework, any other module |
| `application` | Use cases: one user intent each, orchestrating domain objects through ports | own `domain`, `kernel` | `infrastructure`, `presentation`/`transport`, frameworks |
| `infrastructure` | Adapters implementing ports: database, HTTP clients, plugins, generated API client | own `application` and `domain`, `kernel`, `network/` (mobile), the framework it adapts | `presentation`/`transport`, other modules' internals |
| `presentation` (mobile) | Screens, widgets, view models; renders state, sends intents to use cases | own `application` and `domain`, `kernel`, `ui/`, Flutter | `infrastructure`, database, API client, plugins |
| `transport` (API) | HTTP handlers: validate input, call one use case, map result and errors | own `application` and `domain`, `kernel`, `net/http` | `infrastructure`, SQL |

- `domain` imports only its own `domain`, the standard library and `kernel`.
- `application` imports only its own `domain` and `kernel`; it reaches the outside through ports.
- `infrastructure` and `presentation`/`transport` import inward only and never each other.
- A module reaches another module only through its public file (`lib/<module>/<module>.dart`, Go package `modules/<module>`, entry file `module.go`).
- A module that needs another module's data declares its own small type instead of importing the other's entity (AD3).
- Business rules live in `domain` or `application`, never in widgets, handlers, adapters or SQL.
- Only the composition root creates adapters. Nothing imports the composition root.
- Applications never import each other; they meet only in the contract (the API's `openapi.yaml` and each client's checked copy).
- Mobile: Flutter, Drift, plugins and `lib/gen/` appear only in `infrastructure` (Flutter also in `presentation`, `ui/`, `app/`). Drift tables belong to the module that owns the data; `app/database.dart` only lists them and passes a `GeneratedDatabase` to each module's adapter (AD12).
- API: SQL only in `infrastructure` repositories; a module's layers are private by convention only; the Go compiler does not enforce it (AD11).

### Cross-layer flow

- **Device:** widget → view model → use case → port → adapter (Drift or API client). Results and errors come back the same way.
- **API:** router → handler (validate) → use case → port → repository.
- **Errors:** inner layers return typed domain errors; only `transport` maps them to HTTP status and contract error codes; only the app maps codes to user text. No framework error crosses a layer outward (AD5).
- **Local first:** the device writes through its own adapters first; `sync` moves changes later. Feature modules do not know if they are online (AD4).

## Decisions

1. **AD1** — Monorepo, applications separated by directory, no shared code, one OpenAPI contract.
2. **AD2** — A module exists in an application only where it has behavior there (`summary` and `reminders` are mobile-only).
3. **AD3** — Cross-module data shapes are declared by the consumer, not imported from the producer.
4. **AD4** — `sync` is generic: modules expose syncable data through a `SyncSource` port registered in `app/`; `sync` imports no feature module.
5. **AD5** — Errors cross layers as typed domain errors, mapped only at the edge.
6. **AD6** — Rule values both applications need are mirrored in each `kernel/limits` and compared with the contract by a test.
7. **AD7** — The generated Go server lives in `gen/openapi`, not in `platform/`, so a module's `transport` can implement it without importing `platform/`.
8. **AD8** — The authenticated user id travels in the request `context` through `kernel/requestuser`; `platform/jwtauth` sets it, `transport` reads it. The time of the user's last sign-in (the `auth_time` claim, or the newest `amr` timestamp) travels the same way (`WithAuthTime`, `AuthTime`) and is absent when the token has none; account deletion asks for it (AD17).
9. **AD9** — Riverpod providers are declared in `app/`; routing uses `go_router`. A module's screens need use cases without importing `app/`, so the module declares the providers they read, with its port provider (`authGatewayProvider`, `goalsRepositoryProvider`) as an override point; `app/` plugs in the real adapter (`appOverrides()`) and derives what the router watches.
10. **AD10** — The API owns the contract (`apps/api/openapi.yaml`) and the schema (`apps/api/db/`); each client keeps a committed copy of the contract checked by `make check-contract` (PRD D-70).
11. **AD11** — A Go module's public package builds its own adapters from a database handle and a clock that `cmd/api` passes in, so `cmd/api` and other modules import only that package, never a module's layers. This is a convention: there is no `internal/` directory and no tool checks it. `cmd/api` stays the composition root: it creates the pool and the clock and embeds each module's handler in one server struct.
12. **AD12** — Each mobile module owns its Drift tables in `infrastructure/`, generated in modular mode and exported through its public file. `app/` composes the single `AppDatabase` from them and gives each module's adapter a `GeneratedDatabase` (plus the user id), so a module never imports `app/` and its queries are typed.
13. **AD13** — Open Food Facts is asked live and never stored on the server. The API's `products` module is a proxy: name search and barcode lookup read own and shared products from the database and ask Open Food Facts at the same time (Search-a-licious for names, the product API for codes); a name query of 2 characters is answered from the database only. The API keeps an in-memory cache (search 1 h, code 24 h, 2000 entries, successful answers only), a global brake and a pause in the shared limiter (Redis, for all instances together: 30 searches and 80 code lookups a minute, 5 min pause after HTTP 429; the values are constants of the adapter) and a budget per user in the same limiter (15 searches and 30 code lookups a minute under `off-search:<user>` and `off-code:<user>`), so one user cannot use up the brake for the others (SEC2). A cached answer costs no budget. Only the cache is per instance; the API still runs on one (`--max-instances 1`), which is now a choice and not a limit of the code. The guard is the one place that holds these values; `OFFCatalog` takes the user id and the guard declares the `RateLimiter` port it counts with. A call over the budget, or one whose budget cannot be counted (Redis down), is treated like any other failure of Open Food Facts: own and shared products with `off_unavailable = true`. When Open Food Facts does not answer, the response is still 200 with own and shared products and `off_unavailable = true`. The phone never calls Open Food Facts: it keeps a cache of the Open Food Facts products the API returned (`off_products`, Drift schema v6, at most 10 000 per user; the oldest go first, except logged products and live favorites and recents) which serves offline search and scan and stands in when the API cannot answer. The cache is not synced, and it is wiped with the other local data. Migration `0009` deleted the old `source = off` rows and their index; the columns stay for the previous API version.

14. **AD14** — Favorites and recents stay in `products` (`FavoritesStore`, `RecentsStore`, `ToggleFavorite`, `RecordRecent`; Drift adapters in `infrastructure/`). The diary reports a saved entry through its own port `EntryUsageRecorder` (AD3), which `AddEntry` and `EditEntry` call after the save for every source but `manual`; `app/` plugs in an adapter that calls `RecordRecent`. It is best effort: a failure never changes the result of the save. Copying a meal does not touch the recents.
15. **AD15** — The weekly summary is the mobile-only module `summary` (domain aggregation, `WatchWeekSummary`, a `CustomPaint` chart, no chart dependency). It reads entries through its own port `WeekEntries` and takes its goals as its own `WeekGoals` type (AD3); `app/` adapts `EntryRepository.watchRange` and the diary goals. `CopyMeal` writes its copies through `EntryRepository.saveAll`, one transaction, so a failed copy leaves nothing behind.

16. **AD16** — Sync (M6) is generic and the phone is local-first. Each module that owns syncable rows implements a `SyncSource` on the phone (`lib/sync/sync.dart`: `pending`, `markSynced`, `applyRemote`, `discard`, `clear`, contract JSON) and a `sync.Store` on the API (public package `modules/sync`: `Decode`, `Stored`, `Put`, `Changes`; the Go `Querier` carries the open transaction); `app/` and `cmd/api` register them, `sync` imports no feature module. The contract is `POST /v1/sync/push`, `GET /v1/sync/pull` and `GET /v1/sync/entries`. A write bumps `server_seq` from the global sequence `sync_seq`, which is the pull cursor; a push runs in one transaction under `pg_advisory_xact_lock` of the user, one SAVEPOINT per record, and a pull reads one snapshot, so the cursor never skips a record. Conflicts are decided on the server by `updated_at` of the whole record (`sync/internal/domain`: `Clamp`, `Resolve`, `Classify`). The phone marks unsent rows with `pending`. Push is limited per user (SEC1): at most 20 pushes a minute, counted in the shared limiter by the use case `ThrottledPush` in front of `Push` (over the limit: 429 `RATE_LIMITED`; limiter down: 503 `SERVICE_UNAVAILABLE`, the push fails closed and the phone keeps its pending rows); and at most 10 000 entries, 2 000 own products, 2 000 favorites and 100 meals per user, deleted rows counted. A collection owner that has a cap implements the optional port `sync.Counter` (`Count`); `Push` counts the new keys of a batch under the advisory lock and refuses the whole push with 409 `QUOTA_EXCEEDED` when a collection would pass its cap, so the phone keeps its rows. The values live in `kernel/limits` and in `x-user-limits` of the `SyncPush` schema (AD6).

17. **AD17** — Reminders and account deletion (M7). `reminders` is the mobile-only module: up to three daily local notifications (`flutter_local_notifications` with an inexact daily schedule, so no exact-alarm permission); the times live in the Drift table `reminders` (schema v4) and are not synced. The plugin is used only in `reminders/infrastructure` behind the `ReminderScheduler` port, and `app/` reschedules on resume, on a new user and on sign-out. `account` (mobile and API) deletes the account: re-authentication goes through new `AuthGateway` methods (password, or the provider again), and `DELETE /v1/account` deletes the user's rows and marks the account deleted in one transaction, then deletes the user at the auth provider through its admin adapter with the admin key, which comes only from the environment (AD19). A repeated call finishes a half-done deletion. A live account is deleted only after a recent sign-in: the token's sign-in time (AD8) must be at most 10 minutes old (`domain.ReauthWindow`), otherwise 403 `REAUTH_REQUIRED`; a token with no sign-in time is refused too, and an account already marked deleted skips the check so the repeat can finish (SEC3). `account` declares its own ports and imports neither `auth` nor `sync` (AD3); `app/` adapts them. Every authenticated route but `DELETE /v1/account` answers `401 ACCOUNT_DELETED` for a valid token of a deleted account (AD19), and the phone wipes its local data without a dialog, whichever call got the answer.

18. **AD18** — Distribution (M8). CI, deploy and measurement tooling lives outside the application code: `.github/workflows`, `Makefile` and `scripts/`; the modules do not know about it. API deploy is one manual workflow in a fixed order (tests, migrations, image build and push, Cloud Run); migrations run before the new API and must be backward compatible, the database is never rolled back, and the API is rolled back by redeploying an earlier image tag. Hosted migrations use a psql runner with a `schema_migrations` table, not the Supabase CLI (the `NNNN_*.sql` names do not fit its format). Mobile builds are plain `flutter build` plus the stores' upload actions, signed from GitHub Secrets (no Fastlane); the build number is the workflow run number and a guard stops a build while the application id is still the placeholder. Every action in the workflows is pinned to a full commit SHA with the version in a comment, and dependency updates are done by hand, not by Dependabot (version updates are off in `.github/dependabot.yml`; the `supabase/postgres` tag is copied from `compose.yaml` to `PSQL_IMAGE` by hand); the CI job `vuln` runs `govulncheck` and `osv-scanner`. Cloud Run is deployed with `--max-instances 1` (AD13); the rate limits are shared in Redis, so raising it is a decision about cost, not a code change.

19. **AD19** — The database and auth do not depend on Supabase (task 06). The schema runs on any Postgres with `pg_trgm`: the user's rows reference the API's own table `public.users(id, created_at, deleted_at)`, not `auth.users`, and the migrations revoke the Supabase data API roles (`anon`, `authenticated`) only where they exist, so on hosted Supabase the tables stay closed to the anon key and on plain Postgres nothing is needed (CI runs every migration and the Go DB tests on `postgres:17`, `make test-portable-schema`). The middleware `platform/userregistry`, right behind the JWT gate, reads the user's row on every authenticated request, inserts it only when it is missing (the first request after the first sign-in, whatever the method; a sign-up alone creates no row) and answers `401 ACCOUNT_DELETED` when `deleted_at` is set; only `DELETE /v1/account` stays open to a deleted account, to finish a half-done deletion. Deleting an account removes the rows and sets `deleted_at` in one transaction under the user's sync advisory lock (`kernel/userlock`, the one statement both `sync` and `account` run; the row stays as a tombstone, so a still-valid token cannot bring the account back), then calls the provider. The provider is configuration: the API reads `AUTH_PROVIDER`, `AUTH_JWKS_URL`, `AUTH_AUDIENCE` (default `authenticated`), optional `AUTH_ISSUER`, `AUTH_ADMIN_URL`, `AUTH_ADMIN_KEY` and `AUTH_SECRET_KEY`; `account` builds the admin adapter and `auth` the sign-in adapter of the provider (`supabase` today; an unknown one stops the start). The app knows no provider: it signs in through the API (AD22). A new provider is a new adapter in `account` and in `auth` plus a new `AUTH_PROVIDER` value, without a new version of the app; see deploy.md, "Changing the auth provider or the database".
20. **AD20** — The user's meals (task 07, BR-005) live in `diary`. `Meal` is an id (`extension type`), not an enum: five defaults have fixed ids (`breakfast`, `second_breakfast`, `lunch`, `snack`, `dinner`), a custom meal has a uuid; the list is `UserMeal` (id, optional name, position), kept in the Drift table `meals` (schema v5) behind `MealRepository`, and edited by the use cases `AddMeal`, `RenameMeal`, `ReorderMeals`, `DeleteMeal` (delete moves the entries in one transaction). The first read of an empty list writes the five defaults with the epoch as their time and not pending, so any real change wins and two phones never duplicate them. The list is the sync collection `meals` (`DriftMealsSyncSource` on the phone; table `public.meals` and the `diary` meals store on the API, no foreign key from `diary_entries.meal`). Names are translated for a default meal without a name of its own. An entry of an unknown meal is shown under the first meal and is not changed. Deleting a meal first completes the history on the phone: `diary` declares the port `MealHistory`, `app/` plugs in an adapter over sync's backfill, and a phone that cannot complete the history deletes nothing, so no entry of the meal is left behind.
21. **AD21** — Own products and the entries logged from them (BR-007). `products` declares the port `OwnProductListener` (`valuesChanged`, `deleted`), which `EditOwn` and `DeleteOwn` call after a successful save (AD3); `app/` plugs in `DetachingProductListener`, which calls the diary's `DetachProduct`. `DetachProduct` runs `EntryRepository.detachProduct`: every live entry of that own product keeps its name and values, gets `source = manual` and no `source_ref`, is stamped with the time and marked pending, so it syncs. A listener failure never fails the product change. `EditEntry` may take a new snapshot only for the product the entry already has, or to turn an entry typed in by hand into the entry of a new own product (`EditSnapshotRejected` otherwise). The old `ProductFromEntry` / `EntryProductCreator` path is removed.
22. **AD22** — Sign-in goes through the API (task 17). The phone calls only `/v1/auth/*` (sign-up, sign-in, `oauth/start`, `exchange`, refresh, reset, password, sign-out); the API module `auth` calls the provider through its port `Provider` (adapter `infrastructure/gotrue`). **PKCE is held by the API:** a start stores the verifier, the flow (`signin`, `signup`, `recovery`, `reauth`) and the hash of the phone's `device_key` in Redis under a random `state` for 10 minutes and puts the `state` into the deep link; `exchange` takes the entry once (GETDEL) and refuses another `device_key`, because the link travels through a custom URL scheme that another app can register. So sign-up, Google, Apple and reset need Redis (503 `AUTH_UNAVAILABLE` without it); sign-in with a password does not. **Limits:** 10 password attempts per account (key: SHA-256 of the normalized email) and 50 per address in 15 minutes, every attempt counted, before the provider is asked; when Redis is down the attempt goes through. **Address:** the last entry of `X-Forwarded-For` (Cloud Run appends it; earlier ones can be made up), else the peer; it goes to the provider as `Sb-Forwarded-For`, which GoTrue accepts only with the secret key `AUTH_SECRET_KEY` as `apikey`. **Errors** are mapped by the provider's `error_code`, never by text; a reset always answers 202. The public routes are an exact list in `platform/httpapi`, held equal to `security: []` in the contract by a test. **On the phone** `ApiAuthGateway` refreshes one call at a time when the token ends within 30 s; only a 401 with a contract code ends the session, any other failure keeps it. A request that had no token is marked, and its 401 is retried by sync like an offline call. Passwords and tokens pass through the API and are never stored or logged.
23. **AD23** — Logs of the API (task 19). `platform/observability` holds a `slog` handler that writes the names Google Cloud Logging reads (`severity`, `message`) and the middleware around the whole HTTP handler. Modules know nothing about it: they call `slog.*Context(ctx, ...)`, and the handler adds the data of the request from the context. **Trace:** the ID Cloud Run sends (`traceparent`, else `X-Cloud-Trace-Context`; only 32 hex characters are accepted) goes into `logging.googleapis.com/trace`, so Logs Explorer groups the lines of one request; without the header or `GCP_PROJECT_ID` (local runs) the lines have a plain `trace_id`. **User:** the lines have the account's UUID as `user_id`, never the email; `RecordUser` takes it right behind the JWT gate, so a request refused before that and a public route have none. **Access log:** one line per request with the method, the route pattern of the contract (`unmatched` for an unknown path), the status and the time, as `ERROR` from 500 up. The URL is never logged, because it holds search words and barcodes; for the same reason the request log Cloud Run writes for `/v1/products/` is excluded from Cloud Logging (`scripts/gcp-observability.sh`). **Panic:** answers 500 `INTERNAL_ERROR` and logs the stack; after the headers were sent it is only logged. **Trade-off:** database errors are logged with their full text, which can hold a value the user typed in; the logs live 30 days. There is no OpenTelemetry.

## Diagrams

### Layers and dependencies

Each arrow points from the dependent layer to the layer it may depend on. Forbidden imports are not drawn.

```mermaid
flowchart TD
    presentation["presentation / transport"] --> application
    infrastructure --> application
    application --> domain
    infrastructure --> domain
    presentation --> domain
    domain --> kernel
    application --> kernel
    presentation --> ui["ui (mobile)"]
    app["app / cmd/api (composition root)"] --> presentation
    app --> infrastructure
```

### System context

The system is the Lean Tracker mobile app and its API; the user, the auth provider (today Supabase Auth) and Postgres are outside it.

```mermaid
flowchart LR
    user(["User"]) -->|logs meals, reads totals| mobile["Lean Tracker mobile app (Flutter, Drift)"]
    mobile -->|HTTP, OpenAPI contract: sign-in, sync, products| api["Lean Tracker API (Go)"]
    mobile -.->|Google or Apple page in the browser| auth["Auth provider (Supabase Auth, GoTrue)"]
    api -->|SQL via pgx| db[("Postgres")]
    api -->|rate limits, started sign-ins| redis[("Redis")]
    api -->|sign-in calls, verifies JWT, deletes users| auth
```
