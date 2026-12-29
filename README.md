<p align="center">
  <img src=".github/assets/readme-header.svg" alt="Lean Tracker" width="420" />
</p>

<p align="center">
  Calorie and macro diary. Track kcal, protein, fat and carbs against your daily limits.
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#configuration">Configuration</a> ·
  <a href="#local-sign-in-stack">Sign-in stack</a> ·
  <a href="#documentation">Docs</a>
</p>

---

## Stack

| Part | Tech | Where |
| --- | --- | --- |
| Mobile app | Flutter (Android, iOS) | [`apps/mobile`](apps/mobile) |
| API | Go, owns the OpenAPI contract and SQL migrations | [`apps/api`](apps/api) |
| Database | PostgreSQL (Docker locally, Supabase hosted) | [`apps/api/db`](apps/api/db) |
| Rate limits, started sign-ins | Redis (Docker locally, Upstash hosted) | [`apps/api/platform/ratelimit`](apps/api/platform/ratelimit) |
| Auth | Supabase Auth (GoTrue) behind the API, a configurable provider | [`apps/auth`](apps/auth) |

## Repository layout

```
apps/
├── api/        Go API: openapi.yaml (the contract), db/ (migrations), cmd/, modules/, platform/, kernel/, gen/
├── auth/       Branded email templates (PL + EN) for the auth stack
└── mobile/     Flutter app: lib/, android/, ios/, assets/
.ai-flow/docs/  PRD, architecture, code quality, deploy, privacy policy
scripts/        Helper scripts called by the Makefile
```

## Requirements

- Docker. Lint, tests and codegen run in pinned images through the `Makefile`.
- `make`
- For running on a device: Flutter and, for a USB phone, Android `adb` on the host.

## Quick start

```sh
cp .env.example .env     # ports and auth settings, git-ignored
make up                  # Postgres, Redis, Supabase Auth, the auth gateway and Mailpit
make db-reset            # apply the auth stub and migrations
make mobile-env          # write apps/mobile/env/local.json from .env
make run-api             # API on http://127.0.0.1:8080
```

Then run the app against it:

```sh
cd apps/mobile
flutter run --dart-define-from-file=env/local.json
```

On a USB phone, `make phone` starts the backend, forwards the API port over the cable and runs the app. Use `make phone SERIAL=<serial>` when several devices are connected.

## Common commands

| Command | What it does |
| --- | --- |
| `make up` / `make down` | Start / stop the local stack |
| `make db-reset` | Drop local data and rebuild the database. Local data is disposable |
| `make run-api` | Build and run the API in Docker (port 8080) |
| `make phone` | Run the app on a USB phone (see above) |
| `make lint` | Go lint, Dart format and analyze |
| `make test` | Go and Flutter unit tests |
| `make test-fast` | Dart unit tests only, skipping widget tests (inner loop) |
| `make check` | Lint and test Go and Flutter side by side |
| `make gen` | Regenerate API clients and server code |
| `make check-contract` | Fail if `apps/mobile/openapi.yaml` differs from the API's |
| `make sync-contract` | Copy `apps/api/openapi.yaml` to the mobile app |
| `make secret-scan` | gitleaks over the whole git history (a few minutes) |

Quick single-package loops:

```sh
make test-dart T=test/diary                      # one Dart package, relative to apps/mobile
make test-go T=./modules/settings/...           # one Go package, relative to apps/api
```

> **Contract changes:** edit `apps/api/openapi.yaml`, run `make sync-contract`, then `make gen`. The `check-contract` CI job fails if the mobile copy drifts.

## Configuration

### API

Copy `.env.example` to `.env` at the repo root. Compose and the Makefile read it.

- **Auth provider:** `AUTH_PROVIDER` (today `supabase`), described by `AUTH_JWKS_URL`, `AUTH_ADMIN_URL`, `AUTH_ADMIN_KEY` and `AUTH_SECRET_KEY`. Optional: `AUTH_AUDIENCE`, `AUTH_ISSUER`. Compose fills the local stack's values when they are empty.
- **Rate limits:** `REDIS_URL` is required: `redis://` locally (`redis://localhost:6379` on the host), `rediss://` on Upstash. The API does not start without it. A password in the URL is a secret.
- **Host ports:** `PORT`, `DB_HOST_PORT`, `REDIS_HOST_PORT`, `AUTH_GATEWAY_PORT`, `MAILPIT_PORT`, `PORTABLE_PG_PORT`. Running the API on the host also needs `PORT`, `DATABASE_URL` and `REDIS_URL`.
- **Email deep link:** `AUTH_REDIRECT_URL`.

> **Warning:** an unreachable `AUTH_JWKS_URL` still starts the API, which then rejects every token.
>
> `AUTH_ADMIN_KEY` is a secret. It lets the API delete users at the auth provider (account deletion). Locally, `make run-api` uses the key from `.cache/auth/service-role.jwt` (written by `make service-role-key`) unless you export one. Hosted, it is a secret of the API deployment. `AUTH_SECRET_KEY` is a secret too: the API sends it with every sign-in call. `make run-api` fills it the same way.

### Mobile

`make mobile-env` writes `apps/mobile/env/local.json` (git-ignored) from the root `.env`. For another setup, copy `apps/mobile/env/example.json` and fill in:

| Key | Meaning |
| --- | --- |
| `API_BASE_URL` | API base URL. The app signs in through the API and holds no key |

Nothing secret goes in the repo.

## Local sign-in stack

`make up` starts Postgres, Redis (the per-user rate limits), Supabase Auth (GoTrue), an nginx gateway on `http://127.0.0.1:54321/auth/v1` and Mailpit.

- **Emails:** confirmation and reset mails land in Mailpit at <http://127.0.0.1:8025>. Their templates are [`apps/auth/email-templates`](apps/auth/email-templates), served by the gateway.
- **Hosted project:** paste the same HTML into the Auth dashboard templates. Gmail hides inline images, so point the `<img>` at a public URL.
- **Emulator and simulator hosts:**
  - Android emulator: `10.0.2.2`, e.g. `API_BASE_URL=http://10.0.2.2:8080`
  - iOS simulator: `127.0.0.1`
- **Secret key:** `AUTH_SECRET_KEY` can be any non-empty value locally. The local Auth does not check it.
- **Running the API on the host** against this stack: set `AUTH_PROVIDER=supabase`, `AUTH_JWKS_URL=http://127.0.0.1:54321/auth/v1/.well-known/jwks.json`, `AUTH_ADMIN_URL=http://127.0.0.1:54321`, `AUTH_ADMIN_KEY` and `AUTH_SECRET_KEY` (the content of `.cache/auth/service-role.jwt`) and `REDIS_URL=redis://localhost:6379`. Compose already points at the gateway and at Redis.
- **Users:** the API keeps its own `public.users` table. A row is created on the first authenticated request, so any valid token of the configured provider works. A deleted account stays as a tombstone and gets `401 ACCOUNT_DELETED`.
- **Google and Apple sign-in** work only against the hosted Supabase project.

## Documentation

- [PRD](.ai-flow/docs/prd.md)
- [Architecture](.ai-flow/docs/architecture.md)
- [Code quality rules](.ai-flow/docs/code-quality.md)
- [Deploy, secrets, rollback, owner setup](.ai-flow/docs/deploy.md)
- [Privacy policy](.ai-flow/docs/privacy-policy.md)
