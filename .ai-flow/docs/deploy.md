# Deploy

**Based on:** [PRD](prd.md) §18.2 | **Architecture:** [architecture.md](architecture.md)

How the project is built, released and rolled back, and what the owner must set up by hand. There is exactly one environment, `test`: one Supabase project and one Cloud Run service. No production environment exists in the MVP.

Claude (and any script in the repo) never deploys, never uploads to a store and never creates accounts or secrets. Every step in "Owner setup" and "Release" is a user action.

## Environments

| Environment | API | Database and auth | Mobile |
| --- | --- | --- | --- |
| local | `make run-api` (Docker, port 8080) | `make up` / `make db-migrate` (`supabase/postgres`, local GoTrue, local Redis) | `--dart-define-from-file=env/local.json` |
| `test` | Cloud Run service `CLOUD_RUN_SERVICE` | one hosted Supabase project (Free plan) | signed APK in a GitHub Release (Google Play and TestFlight later) |

## Pipelines

| Workflow | Trigger | What it does |
| --- | --- | --- |
| `ci.yml` | every push to `main` and every pull request | jobs `contract`, `secrets` (gitleaks over the whole history), `vuln` (`govulncheck` and `osv-scanner`, see "Dependency scan"), `lint`, `test`, `test-db` (migrated Postgres, Go DB tests, migration runner test, and the same migrations and Go DB tests on plain `postgres:17`: `make test-portable-schema`) |
| `deploy-api.yml` | manual (`workflow_dispatch`), on `main` | `test` -> `migrate` -> `build-push` -> `deploy` (each job `needs` the previous one; one deploy at a time) |
| `build-mobile.yml` | manual, on `main` | job `android`: signed APK -> GitHub Release `build-<run number>`; the build number is the run number. The Google Play and TestFlight jobs were removed for now (restore them from the git history of the file) |

Make the CI jobs block merging: GitHub -> Settings -> Branches -> rule for `main` -> require status checks `contract`, `secrets`, `vuln`, `lint`, `test`, `test-db`. This is a repository setting, not code.

### Dependency scan and updates

`make vuln` checks the dependencies for known vulnerabilities: `govulncheck` (version `GOVULNCHECK_VERSION` in the `Makefile`, run inside `GO_IMAGE`) on the Go module, and `osv-scanner` (image `OSV_SCANNER_IMAGE`) on `apps/mobile/pubspec.lock`. It needs the network and fails the CI job `vuln` on a finding. `govulncheck` reports only vulnerable code the API can reach; a finding in `osv-scanner` is a package version, so read it before deciding.

`.github/dependabot.yml` has version updates off: `open-pull-requests-limit: 0` in every entry, so no pull requests are opened for the Go module (`apps/api`), the Dart packages (`apps/mobile`), the GitHub Actions, the Docker base image (`apps/api/Dockerfile`), the images of `compose.yaml` and the Gradle build (`apps/mobile/android`; the Android Gradle plugin, Kotlin and the Gradle wrapper are ignored, they are paired with the Flutter version). Major versions are ignored everywhere. Every action is pinned to a full commit SHA with its version in a comment. Dependency bumps are made by hand. The `golang` tag in the `Dockerfile` must be matched by `GO_IMAGE` in the `Makefile` and `go.mod` (they follow each other), in one commit. A bump of the `supabase/postgres` image in `compose.yaml` is copied by hand to `PSQL_IMAGE` in the `Makefile`, in the same commit. Each change goes through the same CI as any pull request. To turn version updates back on, raise `open-pull-requests-limit` in `dependabot.yml`.

### Secret scan

`make secret-scan` runs `gitleaks` (image `GITLEAKS_IMAGE` in the `Makefile`) over the whole git history, config `.gitleaks.toml`. It takes a few minutes locally (the history holds a 4 MB design bundle). CI checks out with `fetch-depth: 0`, otherwise only the last commit would be scanned.

- A false positive goes into `.gitleaks.toml` with a comment that says why it is not a secret. The anon key of Supabase is public by design.
- A real secret is never allowlisted: the owner rotates it first (new key at the provider, new value in GitHub Secrets), then the finding may be allowlisted by its fingerprint.
- First full scan of the history (49 commits, 2026-12-12): no findings, no exceptions.

## Secrets and variables

Set them in GitHub -> Settings -> Secrets and variables -> Actions. Values never go into the repository, the workflow files or the logs.

### Secrets

The auth names are provider-neutral (`AUTH_*`, AD19); the values below are those of Supabase. Before task 06 they were called `SUPABASE_URL`, `SUPABASE_JWKS_URL`, `SUPABASE_SERVICE_ROLE_KEY` and `SUPABASE_ANON_KEY`: if those exist in GitHub, create the `AUTH_*` ones before the next run of **Deploy API** or **Build mobile**, then delete the old ones. The API also reads two optional variables: `AUTH_AUDIENCE` (default `authenticated`; `deploy-api` passes it when the secret is set) and `AUTH_ISSUER` (empty: `iss` not checked; the workflow does not set it).

| Name | Used by | What it is |
| --- | --- | --- |
| `DATABASE_URL` | `deploy-api` (migrations and the Cloud Run env) | Supabase **pooler** URL in **session mode** (port 5432): `postgres://postgres.<ref>:<db password>@<pooler host>:5432/postgres`. GitHub runners have only IPv4, the direct host is IPv6 only. |
| `REDIS_URL` | `deploy-api` (Cloud Run env) | Upstash Redis URL of the rate limits (SEC1, SEC2, sign-in attempts) and the started sign-ins (AD22): `rediss://default:<password>@<host>:6379`. Holds a password, so it is a secret. The API does not start without it. Create it before the next run of **Deploy API** (step 3b). |
| `AUTH_PROVIDER` | `deploy-api` | `supabase` (the only provider with adapters today; not secret, kept with the rest). |
| `AUTH_JWKS_URL` | `deploy-api` (Cloud Run env) | `https://<ref>.supabase.co/auth/v1/.well-known/jwks.json` |
| `AUTH_AUDIENCE` | `deploy-api` (Cloud Run env) | Optional: the required `aud` of access tokens. Not set: `authenticated` (Supabase). |
| `AUTH_ADMIN_URL` | `deploy-api` (Cloud Run env) | supabase: the project URL `https://<ref>.supabase.co` (the adapters call `/auth/v1/admin/users/<id>` and the sign-in routes under `/auth/v1`). |
| `AUTH_ADMIN_KEY` | `deploy-api` (Cloud Run env) | supabase: the service-role key; lets the API delete users (FR-016). |
| `AUTH_SECRET_KEY` | `deploy-api` (Cloud Run env) | supabase: a secret API key (`sb_secret_...`, Project settings -> API keys). The API sends it as `apikey` with every sign-in call; Supabase accepts the address of the user (`Sb-Forwarded-For`) only with it (AD22). It gives full access to Auth, like the service-role key. The API does not start without it: create it before the next run of **Deploy API**. |
| `GCP_SA_KEY` | `deploy-api` | JSON key of the deploy service account (roles below). |
| `ANDROID_KEYSTORE_BASE64` | `build-mobile` | signing keystore, `base64 -w0 upload.jks` (create it with the `keytool` command in step 6.2; keep the file, a new key means users must uninstall the app first) |
| `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | `build-mobile` | keystore passwords and key alias |
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | none for now | JSON key of the Play service account (only when the Google Play job is restored) |
| `IOS_CERT_P12_BASE64` | none for now | Apple Distribution certificate with its private key, `base64 -i cert.p12` (only when the TestFlight job is restored) |
| `IOS_CERT_PASSWORD` | none for now | password of that `.p12` |
| `IOS_PROFILE_BASE64` | none for now | App Store provisioning profile for the bundle id, `base64 -i profile.mobileprovision` |
| `APP_STORE_API_KEY_ID`, `APP_STORE_API_ISSUER_ID`, `APP_STORE_API_KEY_P8` | none for now | App Store Connect API key (role App Manager) used for the TestFlight upload |

### Variables (not secret)

| Name | Example | Used by |
| --- | --- | --- |
| `GCP_PROJECT_ID` | `lean-tracker-test` | `deploy-api` (also the Cloud Run env: the API names the trace of its log lines with it, AD23) |
| `GCP_REGION` | `europe-central2` | `deploy-api` (Artifact Registry and Cloud Run) |
| `GCP_AR_REPOSITORY` | `lean-tracker` | `deploy-api` (Artifact Registry repository name) |
| `CLOUD_RUN_SERVICE` | `lean-tracker-api` | `deploy-api` |
| `API_BASE_URL` | `https://lean-tracker-api-xxxx.a.run.app` | `build-mobile` (the URL the app calls; known after the first API deploy) |
| `OFF_CONTACT` | `owner@example.com` (optional) | `deploy-api` (contact in the User-Agent of the Open Food Facts calls; empty: none) |

`APP_VERSION` is not set in GitHub: `deploy-api` passes the image tag (a commit SHA, on a rollback the one of `image_tag`) to Cloud Run, and every log line of the API carries it as `version`.

`AUTH_URL` and `AUTH_PUBLIC_KEY` are not used any more: the app signs in through the API (AD22). Delete them from GitHub once the first app built after task 17 is installed; the older app has them built in and keeps working against Supabase directly until then.

## Owner setup (once, in this order)

Nothing here is automated. The task is not closed until the workflows have run on these accounts.

### 1. App identifier (set)

The application id is `io.github.makuchpatryk.leantracker`. A store fixes the id at the first upload, so it must not change after that. Every place below carries the same id and must stay in step with it:

- `apps/mobile/android/app/build.gradle.kts` (`namespace`, `applicationId`) and the package directory and `package` line of `android/app/src/main/kotlin/io/github/makuchpatryk/leantracker/MainActivity.kt`
- `apps/mobile/android/app/src/main/AndroidManifest.xml` (deep link scheme)
- `apps/mobile/ios/Runner.xcodeproj/project.pbxproj` (6 places, including `RunnerTests`) and `apps/mobile/ios/Runner/Info.plist` (URL name and scheme)
- `apps/mobile/lib/app/config.dart` (`AppConfig.authCallbackUrl`: `<application id>://auth-callback`)
- `apps/api/modules/auth/infrastructure/gotrue/gotrue.go` (`callbackURL`, the deep link the API asks the provider to come back to)
- `compose.yaml` (`GOTRUE_SITE_URL`, `GOTRUE_URI_ALLOW_LIST`)
- the hosted Supabase project: Site URL and Redirect URLs (step 2.3)

The job `android` of `build-mobile.yml` runs `scripts/app-id.sh` first and stops if the id is ever a placeholder containing `example` again.

### 2. Supabase (hosted project)

1. Create a project (Free plan). Note the project ref, the database password, the URL (`AUTH_ADMIN_URL`), the service-role key (`AUTH_ADMIN_KEY`) and a secret API key (`AUTH_SECRET_KEY`).
2. Authentication -> Providers: enable Email (confirmation required), Google and Apple.
   - Google: an OAuth client in Google Cloud Console (type Web for Supabase, plus the Android and iOS clients for the app ids); the redirect is Supabase's callback URL shown on the provider page.
   - Apple: a Services ID and a key from the Apple Developer account (step 5), entered on the provider page.
3. Authentication -> URL configuration: Site URL and Redirect URLs `<application id>://auth-callback`. The API adds `?state=...` to the link; Supabase accepts it because the Site URL has the same host, so keep the Site URL set to the deep link.
   - Authentication -> Rate Limits -> turn on **Enable IP address forwarding**, before the first deploy of the API with AD22. Without it Supabase counts every sign-in of every user as one address (the API) and soon answers 429.
4. Email: the built-in sender is rate limited (a few mails per hour). For friends, set up custom SMTP if sign-up mails get stuck.
5. Database connection string: Project settings -> Database -> Connection string -> **Session pooler** -> `DATABASE_URL`.
6. The Free plan pauses a project after 7 days without traffic. Resume it in the dashboard; the first request after that fails until it is up.

Migrations are applied by the workflow (`make db-migrate-remote`): do not run SQL by hand.

### 3. Google Cloud

1. Create a project, enable the APIs Cloud Run Admin, Artifact Registry and Cloud Monitoring (step 3c).
2. Create a Docker repository in Artifact Registry in `GCP_REGION` (name = `GCP_AR_REPOSITORY`).
3. Create a service account for the workflow with only: `Cloud Run Admin`, `Artifact Registry Writer` and `Service Account User` (on the Cloud Run runtime account). Create a JSON key and store it as `GCP_SA_KEY`.
4. The service allows unauthenticated calls (`--allow-unauthenticated`: the API checks the JWT itself, `/v1/health` is public). If an organization policy forbids public services, relax it for this project.
5. Set the variables from the table above. The service is created by the first run of `deploy-api`.

### 3b. Upstash (Redis)

The API counts pushes, Open Food Facts calls and sign-in attempts in a shared Redis and keeps the started sign-ins there (AD13, AD16, AD22). Free of a fixed cost: the Upstash pay-as-you-go plan.

1. Create a Redis database at Upstash in an EU region (the privacy policy names Upstash as a processor with a region in the EU). TLS on.
2. Copy the `rediss://` connection URL (it holds the password) into the GitHub secret `REDIS_URL`.
3. Set a monthly budget in the Upstash dashboard, so an attack on the push route costs at most that (20 pushes a minute per account is about 5 USD a month at pay-as-you-go).
4. If Upstash does not answer, a push is refused with 503 and the phone retries later; a search or scan still answers from own and shared products with `off_unavailable = true`; sign-in with a password works, but sign-up, Google, Apple and the password reset answer 503 until it is back.

### 3c. Logs and alerts

`scripts/gcp-observability.sh` sets up Cloud Logging and Cloud Monitoring (AD23). Run it from the repository with your own `gcloud` login (`gcloud auth login`; an owner or editor of the project). It uses `gcloud beta`, which asks to install that component on the first run.

```sh
GCP_PROJECT_ID=... GCP_REGION=... CLOUD_RUN_SERVICE=... ALERT_EMAIL=... make gcp-observability
```

It makes:

- **A log filter.** An exclusion in the sink `_Default`: the request log Cloud Run writes for `/v1/products/` is not stored, because its URL holds the search words and the barcode. The API's own access log still has a line for each of these requests, with the route and no URL. Logs stored before the exclusion stay until their 30 days are over.
- **An uptime check** of `/v1/health` every 15 minutes, from every checking region. Each call can wake the service up; an outage can be noticed with a delay of over 15 minutes.
- **Two mail alerts** to `ALERT_EMAIL`: the health check fails in two or more regions, and the API answered at least one 5xx in 5 minutes. Alerts on metrics are announced to be paid from 2027-09-01 (about 0.35 USD a month for the 5xx alert).

Run it **before the first deploy**, so no search is ever logged: it sets the filter and stops with "no service ... yet". Run it again after the deploy for the uptime check and the alerts. It is safe to repeat: it updates what it made before (the uptime check stays as it is). If an alert is refused because its metric does not exist yet, wait 10 minutes and repeat. A new `ALERT_EMAIL` gets its own channel and both alerts move to it; delete the old channel in Cloud Monitoring.

Then check:

- Search for a product in the app. In Logs Explorer `log_id("run.googleapis.com/requests") AND httpRequest.requestUrl:"/v1/products/"` must find nothing newer than the filter. A filter with a mistake fails silently, so do not skip this.
- Cloud Monitoring -> Alerting -> Notification channels -> send a test notification to the mail channel, and confirm that the mail came.

### 4. Branch protection

See "Pipelines": require `contract`, `secrets`, `vuln`, `lint`, `test`, `test-db` on `main`.

### 5. Apple (TestFlight) - postponed

Not needed now: the mobile workflow builds only the Android APK.

1. Apple Developer Program membership.
2. Register the App ID (bundle id from step 1) and create the app in App Store Connect.
3. Create an Apple Distribution certificate; export it with its private key as `.p12` -> `IOS_CERT_P12_BASE64`, `IOS_CERT_PASSWORD`.
4. Create an App Store provisioning profile for the bundle id -> `IOS_PROFILE_BASE64`.
5. App Store Connect -> Users and Access -> Integrations -> create an API key (App Manager) -> `APP_STORE_API_KEY_ID`, `APP_STORE_API_ISSUER_ID`, `APP_STORE_API_KEY_P8`.
6. Privacy policy: publish `.ai-flow/docs/privacy-policy.md` (fill `{{CONTACT_NAME}}`, `{{CONTACT_EMAIL}}`, `{{DATE}}` first) at a public URL, for example GitHub Pages, and enter the URL in App Store Connect.
7. External testers (friends outside your team): add a TestFlight group; the first build of a version goes through Apple's beta review, which can take a day or more.

### 6. Android signing key (Google Play postponed)

For the APK in a GitHub Release only steps 2 and 5 are needed; the rest is for Google Play later.

1. Play Console developer account; create the app with the package name from step 1.
2. Generate the upload key: `keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000`; keep the file and passwords safe (a password manager), never in the repo. Store `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Use Play App Signing.
3. Create a service account in Google Cloud, give it access in Play Console (Users and permissions) to release to testing tracks, store its JSON as `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`.
4. Fill the store listing basics and the privacy policy URL, create an internal testing track and add the testers' emails. If the workflow's first upload is rejected because the app has no release yet, upload the first bundle by hand in the Console once.
5. A local signed build needs `apps/mobile/android/key.properties` (git-ignored) with `storeFile`, `storePassword`, `keyAlias`, `keyPassword`. Without it the release build is unsigned; it is never signed with the debug key.

## Release

### API

1. Merge to `main`, wait for CI to be green.
2. Actions -> **Deploy API** -> Run workflow on `main`, leave `image_tag` empty.
3. The workflow runs the tests, applies the migrations with `scripts/migrate-remote.sh`, builds and pushes the image tagged with the commit SHA and deploys it to Cloud Run, then checks `/v1/health`.
4. If a job fails, the next ones do not run. A migration that passed stays applied: the previous API keeps working because migrations must be backward compatible.

The first deploy with sign-in through the API (AD22) needs this order: set `AUTH_SECRET_KEY`, turn on IP address forwarding (step 2.3), deploy the API, then build the app. The older app keeps working meanwhile, because it talks to Supabase directly. After the deploy check:

- **The address of the user.** Call `POST /v1/auth/sign-in` with a made-up `X-Forwarded-For: 1.2.3.4` and look at the Auth logs in Supabase: the address must be yours, not `1.2.3.4`. The API takes the last entry, which Cloud Run appends.
- **The links.** Sign up, reset the password and sign in with Google and Apple on a phone: the link must come back with both `code` and `state`.
- **Refresh token reuse.** Authentication -> Sessions: note the reuse interval. A phone that loses the answer of a refresh repeats it with the same token, which works only within that time.

### Reading the logs

Google Cloud Console -> Logs Explorer, resource "Cloud Run Revision". Logs are kept for 30 days.

- **What failed:** `severity>=ERROR`. The access log (`jsonPayload.message="request"`) has `method`, `route`, `status`, `duration_ms`, `user_id` and `version`; a panic has its `stack`.
- **All lines of one request:** open a line and choose "Show entries for this trace" (field `trace`).
- **One account:** `jsonPayload.user_id="<uuid>"` (the id in `public.users`). The logs never hold an email.
- **One route:** `jsonPayload.route="GET /v1/products/search"`.

Locally the same lines are in `docker compose logs api`, with `trace_id` instead of `trace`.

### Migrations

- Forward-only files `apps/api/db/migrations/NNNN_name.sql`, applied in name order, one transaction per file, recorded in `public.schema_migrations(name, applied_at)`. An applied file is skipped on the next run; the runner stores the name, not a checksum, so **never edit an applied file**, add a new one.
- Write each migration so that the previous API version still works on the new schema (add columns as nullable or with a default, drop things one release later).
- `0000_users.sql` creates `public.users`, which the user tables reference (AD19). `0001`-`0005` were edited in place in task 06, while the hosted database was still empty: a local database built from the old files needs `make db-reset`.
- There is no automatic rollback of the database. A broken migration is fixed by a new migration, by hand in the Supabase SQL editor if needed.
- Locally: `make db-migrate` (empty Postgres). Against a hosted database: `DATABASE_URL=... make db-migrate-remote`. The runner has its own test: `make test-migrate-remote` (empty database, repeat run, new file, failing file).

### Mobile

1. Make sure the API is deployed and `API_BASE_URL` is set.
2. Actions -> **Build mobile** -> Run workflow on `main`.
3. The workflow builds a signed APK and publishes it as the GitHub Release `build-<run number>` (asset `lean-tracker-<run number>.apk`). On the phone: open the release page, download the APK and install it (allow "install unknown apps" for the browser once). The repository is public, so the APK is downloadable by anyone with the link; it holds only the API URL and no key. An update installs over the previous build only when it is signed with the same keystore.

### Rollback

- **API:** run **Deploy API** with `image_tag` = a previous commit SHA that is in Artifact Registry (`gcloud artifacts docker images list <region>-docker.pkg.dev/<project>/<repository>`). Tests, migrations and the build are skipped; only that image is deployed. The database stays on the newer schema (hence backward-compatible migrations).
- **Mobile:** run **Build mobile** again (a newer build); an older APK cannot be installed over a newer one. Delete a bad build from GitHub -> Releases.

## Open Food Facts (live lookup)

> **Status: not deployed yet.** The hosted Supabase project and the API are not connected yet, so this section describes the target state. When the first **Deploy API** runs (with migration `0009`), update this note and confirm that the hosted database is in the state described below.

The API asks Open Food Facts live and stores none of its products (ARCHITECTURE AD13). There is no import, so the hosted database starts with own and shared products only and nothing has to be loaded by hand.

- **Limits.** The API keeps an in-memory cache and a global brake towards Open Food Facts (30 searches and 80 codes a minute, 5 minutes of pause after HTTP 429); their values are constants in the adapter. The brake and the pause are counted in Redis (`REDIS_URL`) for all instances together; only the cache is per instance. **Deploy API** still passes `--max-instances 1` to Cloud Run: raising it needs no code change, but more instances mean more real calls, because each fills its own cache. On top of the brake each user has a budget of 15 searches and 30 codes a minute, so one account cannot use up the brake. **Check the limits with Open Food Facts before the first public use**: they document 10 searches and 100 product reads a minute per IP, and the search brake is above that.
- **Contact.** Optional repository variable `OFF_CONTACT` (for example an email address): it goes into the User-Agent of the calls (`LeanTracker/1.0 (<contact>)`). Empty leaves the parentheses out. Open Food Facts asks every client to name itself, so set it before the first public use.
- **Migration `0009`** deletes the Open Food Facts rows the old import wrote (none on a fresh hosted database) and drops their unique index.

## NFR verification

Run against the hosted `test` environment and write the result here. A threshold that is not met blocks closing M8 until it is fixed or the owner accepts it in the PRD.

| NFR | Threshold | How | Date | Result | Accepted / fixed |
| --- | --- | --- | --- | --- | --- |
| NFR-001 barcode lookup (API part) | p95 <= 4 s | `API_BASE_URL=... API_TOKEN=... make load-barcode` | | | |
| NFR-001 scan to saved entry (on a device) | <= 4 s p95, UF flow | stopwatch on a real phone, 20 scans | | | |
| NFR-002 local save (code) | p95 <= 300 ms | `make test-dart T=test/diary/infrastructure/entry_save_time_test.dart` | | | |
| NFR-002 local save (device) | p95 <= 300 ms, Android 10 / iOS 16 | on a real phone | | | |
| NFR-003 cold start | <= 3 s | `API_BASE_URL=... IDLE_WAIT_SECONDS=900 make cold-start` (wait for scale to zero first) | | | |

`API_TOKEN` is an access token of a test user (it lasts one hour; do not commit or paste it anywhere):

```sh
curl -s "$API_BASE_URL/v1/auth/sign-in" \
  -H 'Content-Type: application/json' -d '{"email":"<test user>","password":"<password>"}'
```

Take `access_token` from the answer.

## Changing the auth provider or the database

Nothing in the schema or the modules depends on Supabase (AD19); Supabase is one adapter in two modules of the API. The app does not know the provider (AD22).

- **Database.** Any Postgres 13+ with the `pg_trgm` extension (the migrations create it; the role needs the right to). Point `DATABASE_URL` at it and run the migrations (`make db-migrate-remote`). The guarded `revoke` blocks skip the Supabase roles where they do not exist. `make test-portable-schema` proves the schema on plain Postgres.
- **Auth provider.** The provider must issue JWTs signed with ES256 or RS256, published as a JWKS, with a UUID `sub`. Then:
  0. Tokens: the account deletion asks for a recent sign-in, so the provider's access token must carry the sign-in time as an `auth_time` claim (seconds since the epoch) or as `amr` entries with a `timestamp` (what Supabase issues). A provider with neither makes `DELETE /v1/account` answer 403 `REAUTH_REQUIRED` for every user.
  1. API: a new adapter of `application.AuthAdmin` in `apps/api/modules/account/infrastructure/` and a new case in `NewAuthAdmin` for its `AUTH_PROVIDER` value, and a new adapter of `application.Provider` in `apps/api/modules/auth/infrastructure/` with its case in `auth.New`; set `AUTH_PROVIDER`, `AUTH_JWKS_URL`, `AUTH_AUDIENCE`, `AUTH_ISSUER` (recommended), `AUTH_ADMIN_URL`, `AUTH_ADMIN_KEY`, `AUTH_SECRET_KEY`.
  2. Mobile: nothing. The app keeps calling `/v1/auth/*`; the users sign in once more.
  3. Users: the user ids are the provider's `sub`; existing rows in `public.users` keep working only if the new provider keeps the same ids. Otherwise the users start empty.

## What Claude may run

- Allowed: `make` targets that work locally (`gen`, `lint`, `test`, `db-migrate`, `test-go-db`, `test-migrate-remote`, `test-portable-schema`, `secret-scan`, `vuln`), and the scripts above against local services.
- Never: the workflows, `gcloud`, store uploads, `make db-migrate-remote`, `make load-barcode` or `make cold-start` against a hosted environment, `make gcp-observability`, anything that needs a secret from the list above, and any Open Food Facts import tool against a hosted database.
