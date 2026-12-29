| Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- |
| 2026-12-29 14:17 | implement | Decision: workspace: feature branch | feature branch feature/17-api-tech-debt |
| 2026-12-29 14:17 | implement | base: dc809ab32cd9f42bce6885cce3b70be78d0de7f1 | |
| 2026-12-29 14:17 | implement | Decision: stops: only when something comes up | |
| 2026-12-29 14:17 | implement | lock: locks/implement-eed8c9d3-fcc1-4785-a356-55b7941c2d3c.lock | |
| 2026-12-29 14:20 | implement | Decision: global OFF brake and pause in Redis: goal and analysis Q2/Q11 have no step | add to this run as part of plan step 4 |
| 2026-12-29 14:23 | implement | Decision: PKCE bound to the phone: a link alone must not be enough for exchange | device key: random `device_key` in secure storage, its hash stored next to the verifier in Redis |
| 2026-12-29 14:23 | implement | Decision: contract extension | `Session` gets `email` and `reauth_method`; `flow` gets `reauth` |
| 2026-12-29 14:23 | implement | Decision: browser opening after supabase_flutter is removed | add `url_launcher` as a direct dependency |
| 2026-12-29 14:23 | implement | Decision: AUTH_SECRET_KEY in `.github/workflows/deploy-api.yml` | add with plan step 10 |
| 2026-12-29 14:23 | implement | S1 started: openapi.yaml: /v1/auth/* routes, schemas, error codes; sync-contract, gen | |
| 2026-12-29 14:25 | implement | S1 done: openapi.yaml: /v1/auth/* routes, schemas, error codes | files: apps/api/openapi.yaml, apps/mobile/openapi.yaml, apps/api/internal/gen/openapi/openapi.gen.go, apps/mobile/lib/gen/**; make sync-contract, gen-go, gen-dart run; check-contract not run (checks blocked); snapshot: dc809ab |
| 2026-12-29 14:25 | implement | S2 started: kernel/limits: login attempts, window, PKCE state TTL | |
| 2026-12-29 14:25 | implement | S2 done: kernel/limits: login attempts, window, PKCE state TTL | files: apps/api/internal/kernel/limits/limits.go, limits_contract_test.go; also the lengths of the auth fields; snapshot: 1f0e058 |
| 2026-12-29 14:25 | implement | S3 started: kernel/userlock: one SQL constant for the user lock | |
| 2026-12-29 14:25 | implement | S3 done: kernel/userlock: one SQL constant for the user lock | files: apps/api/internal/kernel/userlock/userlock.go, sync unit_of_work.go, account user_data.go, user_data_test.go; snapshot: 34f36a8 |
| 2026-12-29 14:25 | implement | S4 started: platform/ratelimit: Put and Take for the PKCE store; global Open Food Facts brake and pause in Redis | |
| 2026-12-29 14:27 | implement | S4 done: platform/ratelimit: Put and Take for the PKCE store; global Open Food Facts brake and pause in Redis | files: platform/ratelimit/ratelimit.go, ratelimit_test.go, products off_guard.go, off_guard_test.go, application/ports.go, products.go; extension: Has, brake and pause keys (user decision); snapshot: f07250f |
| 2026-12-29 14:27 | implement | S5 started: userregistry: select first, insert only a missing row | |
| 2026-12-29 14:27 | implement | S5 done: userregistry: select first, insert only a missing row | files: platform/userregistry/userregistry.go, userregistry_test.go; snapshot: 3874700 |
| 2026-12-29 14:27 | implement | S6 started: httpapi router: exact public auth paths | |
| 2026-12-29 14:27 | implement | S6 done: httpapi router: exact public auth paths | files: platform/httpapi/router.go, router_test.go; also a 16 KB body cap on the auth routes; snapshot: b8a823b |
| 2026-12-29 14:27 | implement | S7 started: config: AUTH_SECRET_KEY required | |
| 2026-12-29 14:27 | implement | S7 done: config: AUTH_SECRET_KEY required | files: platform/config/config.go, config_test.go; snapshot: d598f6b |
| 2026-12-29 14:27 | implement | S8 started: auth module: domain, application, gotrue adapter, transport | |
| 2026-12-29 14:33 | implement | S8 done: auth module: domain, application, gotrue adapter, transport | files: apps/api/internal/auth/** (14 files with tests); device key check (user decision); no Clock port: GoTrue returns expires_at; the callback deep link is a constant of the gotrue adapter; snapshot: 7a4cf42 |
| 2026-12-29 14:33 | implement | S9 started: cmd/api: wire the auth module | |
| 2026-12-29 14:33 | implement | S9 done: cmd/api: wire the auth module | files: apps/api/cmd/api/main.go, server.go; snapshot: 24f5b60 |
| 2026-12-29 14:33 | implement | S10 started: compose, Makefile, .env.example, deploy-api.yml: AUTH_SECRET_KEY and Sb-Forwarded-For | |
| 2026-12-29 14:33 | implement | S10 done: compose, Makefile, .env.example, deploy-api.yml: AUTH_SECRET_KEY and Sb-Forwarded-For | files: compose.yaml, Makefile, .env.example, .github/workflows/deploy-api.yml (user decision); snapshot: e6789fa |
| 2026-12-29 14:34 | implement | Decision: failed sign-in link: show a message or stay silent | snackbar in app.dart with existing ARB texts; no screen changes |
| 2026-12-29 14:34 | implement | S11 started: pubspec: remove supabase_flutter, add app_links and url_launcher | |
| 2026-12-29 14:35 | implement | S11 done: pubspec: remove supabase_flutter, add app_links and url_launcher | files: apps/mobile/pubspec.yaml, pubspec.lock; flutter pub get run in the container; snapshot: 6ef3c37 |
| 2026-12-29 14:35 | implement | S12 started: auth/infrastructure: session store, callback link, API gateway; remove the Supabase adapter | |
| 2026-12-29 14:37 | implement | S12 done: auth/infrastructure: session store, callback link, API gateway; remove the Supabase adapter | files: auth_session_store.dart, auth_callback.dart, api_auth_gateway.dart new; supabase_auth_gateway, auth_factory, auth_error_mapping, secure_session_storage, auth_adapter removed; auth.dart, auth_gateway.dart, auth_providers.dart; snapshot: 9e71243 |
| 2026-12-29 14:37 | implement | S13 started: api_auth_gateway: single-flight refresh, status stream | |
| 2026-12-29 14:37 | implement | S13 done: api_auth_gateway: single-flight refresh, status stream | files: api_auth_gateway.dart (written with S12); snapshot: d1d71bf |
| 2026-12-29 14:37 | implement | S14 started: api_auth_failure: contract codes to AuthFailure | |
| 2026-12-29 14:37 | implement | S14 done: api_auth_failure: contract codes to AuthFailure | files: api_auth_failure.dart (written with S12); 502, 503 and 504 without a code are NoConnection too; snapshot: d1d71bf |
| 2026-12-29 14:37 | implement | S15 started: app: config, bootstrap, providers, http client without the SDK | |
| 2026-12-29 14:37 | implement | S15 done: app: config, bootstrap, providers, http client without the SDK | files: app/config.dart, bootstrap.dart, providers.dart, http_client.dart, app.dart (snackbar, user decision), router.dart (comment), network/missing_token.dart; the gateway restores the session, bootstrap no longer waits; written with S12; snapshot: d1d71bf |
| 2026-12-29 14:37 | implement | S16 started: sync: 401 without a token is retried | |
| 2026-12-29 14:37 | implement | S16 done: sync: 401 without a token is retried | files: sync/infrastructure/api_sync.dart; sync_api.dart, sync_outcome.dart, sync_engine.dart comments only: the existing outcome offline is the retry, no new one; written with S12; snapshot: d1d71bf |
| 2026-12-29 14:37 | implement | S17 started: account_adapters: re-authentication through the API | |
| 2026-12-29 14:37 | implement | S17 done: account_adapters: re-authentication through the API | files: app/account_adapters.dart (comments; the logic is in ApiAuthGateway: sign-in with user id check, oauth/start with purpose reauth, no lastSignInAt); written with S12; snapshot: d1d71bf |
| 2026-12-29 14:37 | implement | S18 started: build configuration without Supabase | |
| 2026-12-29 14:37 | implement | S18 done: build configuration without Supabase | files: apps/mobile/env/example.json, scripts/mobile-env.sh, scripts/phone.sh, .github/workflows/build-mobile.yml, Makefile (comments), .env.example; snapshot: d1d71bf |
| 2026-12-29 14:37 | implement | S19 started: Dart tests | |
| 2026-12-29 14:38 | implement | S19 done: Dart tests | files: test/auth/infrastructure/ (fake_auth_api, api_auth_gateway, auth_session_store, auth_callback), test/app/config, http_client, app, sync_wiring, test/sync/infrastructure/api_sync, test/support/fakes; three SDK tests removed; written, not run; snapshot: 359d36b |
| 2026-12-29 14:38 | implement | S20 started: documents: architecture, app-flow, deploy, prd, privacy-policy, local-android-testing, README | |
| 2026-12-29 14:41 | implement | S20 done: documents | files: architecture.md (AD22, AD13, AD18, AD19), app-flow.md, deploy.md, prd.md, privacy-policy.md, local-android-testing.md, README.md, apps/mobile/README.md; kernel/limits/limits.go (package comment); snapshot: ffc0241 |
| 2026-12-29 14:41 | implement | lock released | |
| 2026-12-29 15:58 | implement | Decision: headroom: show | |
| 2026-12-29 15:58 | implement | headroom | tokens ~7,351,900 without, ~-2,837,500 with, ~10,189,400 saved (66,167 compression, 10,123,204 cache-read); cost $83.22 without, $11.37 with, $71.85 saved ($0.53 compression, $71.32 cache); requests 34 (32 compressed, 3 not) |
| 2026-12-29 15:58 | implement | finished | 20 steps done, 0 left |
