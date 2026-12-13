# Lean Tracker

Calorie and macro diary: track kcal, protein, fat and carbs against your daily limits. Flutter mobile app, Go API, Supabase Postgres.

## Layout

- `apps/mobile` — Flutter app (Android, iOS)
- `apps/api` — Go API, owns the OpenAPI contract (`apps/api/openapi.yaml`) and the SQL migrations (`apps/api/db/`)
- `docs/` — PRD, architecture, code quality rules

## Requirements

- Docker (every tool runs in a pinned image through the `Makefile`)
- `make`

## Common commands

```sh
make up          # start local Postgres, Supabase Auth, the Auth gateway and Mailpit
make auth-keys   # create the local Auth signing key (also run by make up)
make db-reset    # drop local data, apply auth stub and migrations, restart the Auth stack
make run-api     # build and run the API in Docker (port 8080)
make lint        # Go lint, Dart format and analyze
make check-contract  # fail if apps/mobile/openapi.yaml differs from the API's
make test        # Go and Flutter unit tests
make gen         # regenerate API clients and server code
make sync-contract   # copy apps/api/openapi.yaml to apps/mobile/openapi.yaml
make secret-scan     # gitleaks over the whole git history (a few minutes)
```

`make check-contract` (its own CI job) fails if the mobile copy of the contract differs from the API's. After changing the contract, run `make sync-contract`, then `make gen`.

## Configuration

- API: copy `.env.example` (root) to `.env`. The auth provider is configuration (`AUTH_PROVIDER`, today `supabase`), described by `AUTH_JWKS_URL`, `AUTH_ADMIN_URL`, `AUTH_ADMIN_KEY` and the optional `AUTH_AUDIENCE` and `AUTH_ISSUER`; compose fills the local stack's values when they are empty. Running the API on the host also needs `PORT` and `DATABASE_URL` from the same file. The same file sets the host ports of the local stack (`PORT`, `DB_HOST_PORT`, `AUTH_GATEWAY_PORT`, `MAILPIT_PORT`, `PORTABLE_PG_PORT`) and the auth email deep link (`AUTH_REDIRECT_URL`); compose and the Makefile read it, and `make mobile-env` copies the ports into `apps/mobile/env/local.json`. An unreachable `AUTH_JWKS_URL` starts the API, which then rejects every token. `AUTH_ADMIN_KEY` is a secret: it lets the API delete users at the auth provider (account deletion). Locally `make run-api` uses the key from `.cache/auth/service-role.jwt` (written by `make service-role-key`) unless it is exported; hosted, it is a secret of the API deployment.
- Mobile: `make mobile-env` writes `apps/mobile/env/local.json` (git-ignored) from the root `.env` (ports, `AUTH_PROVIDER`, optional `MOBILE_HOST` and `MOBILE_AUTH_PUBLIC_KEY`); for another setup copy `apps/mobile/env/example.json` and fill `AUTH_PROVIDER`, `AUTH_URL`, `AUTH_PUBLIC_KEY` and `API_BASE_URL`. Run with `flutter run --dart-define-from-file=env/local.json`. Nothing secret goes in the repo.

## Local sign-in stack

`make up` starts Postgres, Supabase Auth (GoTrue), an nginx gateway on `http://127.0.0.1:54321/auth/v1` and Mailpit.

- Confirmation and reset emails land in Mailpit: <http://127.0.0.1:8025>. Their look is `apps/auth/email-templates/*.html` (PL + EN, mascot embedded as an inline image), served by the gateway; for a hosted project paste the same HTML in the Auth dashboard templates. Gmail hides inline images: a hosted project should point the `<img>` at a public URL.
- On the Android emulator the host is `10.0.2.2`: `AUTH_URL=http://10.0.2.2:54321`, `API_BASE_URL=http://10.0.2.2:8080`. On the iOS simulator use `127.0.0.1`.
- `AUTH_PUBLIC_KEY` (the Supabase anon key) for the local stack is any non-empty value; the local Auth does not check it.
- Run the API against it on the host with `AUTH_PROVIDER=supabase`, `AUTH_JWKS_URL=http://127.0.0.1:54321/auth/v1/.well-known/jwks.json` and `AUTH_ADMIN_URL=http://127.0.0.1:54321`; in compose the defaults already point at the gateway.
- The API keeps its own `public.users` table: a user's row is created on the first authenticated request, so any valid token of the configured provider works. A deleted account stays as a tombstone and gets `401 ACCOUNT_DELETED`. After pulling the migrations of task 06, rebuild the local database with `make db-reset`.
- Google and Apple sign-in work only against the hosted Supabase project.

## Docs

- [Deploy, secrets, rollback, owner setup](.ai-flow/docs/deploy.md)
- [Privacy policy](.ai-flow/docs/privacy-policy.md)
- [PRD](.ai-flow/docs/prd.md)
