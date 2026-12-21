| Id | Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- | --- |
| E39 | 2026-12-19 22:23 | implement | source plan | tech-analysis/fix-security-1.md |
| E40 | 2026-12-19 22:23 | implement | Decision: workspace: feature branch | feature/13-security-audit |
| E41 | 2026-12-19 22:23 | implement | Decision: stops: only when something comes up | |
| E42 | 2026-12-19 22:23 | implement | lock: locks/implement-4d258a6d-a290-47a4-9f73-2457f62cfb3a.json | |
| E43 | 2026-12-19 22:23 | implement | headroom baseline | requests 310 (257 compressed, 43 uncompressed); tokens removed 208373; avg 1.1%; cost without $10.93, with $9.70; compression savings $1.23; cache savings $94.69; cache-read tokens n/a (session), lifetime 1935831988 |
| E44 | 2026-12-19 22:24 | implement | S1 started: Redis client and platform/ratelimit Limiter |  |
| E45 | 2026-12-19 22:24 | implement | S1 done: Redis client and platform/ratelimit Limiter | files: apps/api/go.mod, go.sum, internal/platform/ratelimit/ratelimit.go, ratelimit_test.go; snapshot: 3ad4c2e (HEAD, only untracked task dir); window = INCR + EXPIRE NX in one TxPipeline |
| E46 | 2026-12-19 22:24 | implement | S2 started: REDIS_URL in config, .env.example, deploy-api.yml |  |
| E47 | 2026-12-19 22:24 | implement | S2 done: REDIS_URL in config, .env.example, deploy-api.yml | files: apps/api/internal/platform/config/config.go, config_test.go, .env.example, .github/workflows/deploy-api.yml; snapshot: 3ad4c2e; REDIS_HOST_PORT added to .env.example for step 3 |
| E48 | 2026-12-19 22:25 | implement | S3 started: compose Redis service |  |
| E49 | 2026-12-19 22:25 | implement | S3 done: compose Redis service | files: compose.yaml, Makefile (redis in up/db-migrate, TEST_REDIS_URL in test-go-db and test-portable-schema); snapshot: 3ad4c2e |
| E50 | 2026-12-19 22:25 | implement | S4 started: openapi contract, gen-go, sync-contract |  |
| E51 | 2026-12-19 22:25 | implement | S4 done: openapi contract, gen-go, sync-contract | files: apps/api/openapi.yaml, apps/mobile/openapi.yaml, apps/api/internal/gen/openapi/openapi.gen.go; snapshot: 3ad4c2e; limits carried by x-user-limits on SyncPush; Dart gen deferred to S11; contract comparison target not run in implement |
| E52 | 2026-12-19 22:26 | implement | S5 started: kernel/limits caps (API and mobile) with AD6 tests |  |
| E53 | 2026-12-19 22:26 | implement | S5 done: kernel/limits caps (API and mobile) with AD6 tests | files: apps/api/internal/kernel/limits/limits.go, limits_contract_test.go, apps/mobile/lib/kernel/limits/limits.dart, apps/mobile/test/kernel/limits_contract_test.dart; snapshot: 3ad4c2e |
| E54 | 2026-12-19 22:27 | implement | S6 started: Count on sync stores |  |
| E55 | 2026-12-19 22:27 | implement | deviation: S6 Count is the optional port sync.Counter, not a method of sync.Store - recents and settings need no cap, and a stub Count on them would be dead code (ISP, AF-style like AfterPusher) |  |
| E56 | 2026-12-19 22:27 | implement | S6 done: Count on sync stores | files: sync/internal/domain/ports.go, sync/sync.go, diary entries_store.go, meals_store.go, products own_products_store.go, favorites_store.go, and DB tests (entries_store_test.go, meals_store_test.go, sync_stores_test.go); snapshot: 3ad4c2e |
| E57 | 2026-12-19 22:29 | implement | S7 started: quota check in push, 409 mapping |  |
| E58 | 2026-12-19 22:29 | implement | S7 done: quota check in push, 409 mapping | files: sync/internal/application/push.go, push_test.go, fakes_test.go; sync/internal/domain/errors.go; sync/internal/transport/handler.go, handler_test.go; sync/sync_test.go (DB tests); snapshot: 3ad4c2e |
| E59 | 2026-12-19 22:29 | implement | S8 started: per-user push rate limit |  |
| E60 | 2026-12-19 22:29 | implement | deviation: S8 limit lives in application (ThrottledPush decorator over Push, new domain.RateLimiter port, sync.New takes the limiter), not in the transport handler - the numbers are a business rule (architecture.md: never in handlers) |  |
| E61 | 2026-12-19 22:29 | implement | S8 done: per-user push rate limit | files: sync/internal/application/throttle.go, throttle_test.go; sync/internal/domain/ports.go, errors.go; sync/sync.go; sync/internal/transport/handler.go (429, 503), handler_test.go; cmd/api/main.go (ratelimit.Open from REDIS_URL); snapshot: 3ad4c2e |
| E62 | 2026-12-19 22:30 | implement | S9 started: jwtauth Claims with AuthTime |  |
| E63 | 2026-12-19 22:30 | implement | S9 done: jwtauth Claims with AuthTime | files: platform/jwtauth/verifier.go, middleware.go, verifier_test.go, middleware_test.go; kernel/requestuser/requestuser.go, requestuser_test.go (AD8: auth time travels in context like the user id); httpapi/userregistry needed no change; snapshot: 3ad4c2e |
| E64 | 2026-12-19 22:31 | implement | S10 started: DELETE /v1/account needs a recent sign-in |  |
| E65 | 2026-12-19 22:31 | implement | S10 done: DELETE /v1/account needs a recent sign-in | files: account/account.go, internal/domain/errors.go, internal/application/delete_account.go (+test), internal/infrastructure/user_data.go (+test: IsDeleted), internal/transport/handler.go (+test), cmd/api/main.go; window 10 min in domain.ReauthWindow; snapshot: 3ad4c2e |
| E66 | 2026-12-19 22:31 | implement | S11 started: Dart client regeneration |  |
| E67 | 2026-12-19 22:31 | implement | S11 done: Dart client regeneration | files: apps/mobile/lib/gen/account/account_client.dart, gen/models/error.g.dart, error_code.dart, gen/sync/sync_client.dart; no app logic changed (no code outside lib/gen reads ErrorCode); Dart lint and tests not run in implement; snapshot: 3ad4c2e |
| E68 | 2026-12-19 22:33 | implement | S12 started: per-user Open Food Facts budget |  |
| E69 | 2026-12-19 22:33 | implement | S12 done: per-user Open Food Facts budget | files: products/internal/application/ports.go, search.go, fakes_test.go, products_test.go; products/internal/infrastructure/off_guard.go, off_guard_test.go, off_client.go (comment); products/internal/transport/handler_test.go; products/products.go (New takes the limiter); cmd/api/main.go; global search brake 8 -> 30, user budget 15 searches and 30 codes a minute; OFFClient stays user-free behind a private offSource (ISP); snapshot: 3ad4c2e |
| E70 | 2026-12-19 22:33 | implement | S13 started: pin GitHub Actions to full SHAs |  |
| E71 | 2026-12-19 22:33 | implement | S13 done: pin GitHub Actions to full SHAs | files: .github/workflows/ci.yml, deploy-api.yml, build-mobile.yml (18 uses: lines); SHAs read with git ls-remote from the official repos (checkout v4.4.0, cache v4.3.0, setup-java v4.9.1, flutter-action v2.24.0 peeled commit, auth v2.1.13, setup-gcloud v2.2.1); snapshot: 3ad4c2e |
| E72 | 2026-12-19 22:33 | implement | S14 started: dependabot.yml |  |
| E73 | 2026-12-19 22:33 | implement | S14 done: dependabot.yml | files: .github/dependabot.yml (gomod /apps/api, pub /apps/mobile, github-actions /, docker /apps/api, weekly); snapshot: 3ad4c2e |
| E74 | 2026-12-19 22:34 | implement | S15 started: vuln target and CI job vuln |  |
| E75 | 2026-12-19 22:34 | implement | S15 done: vuln target and CI job vuln | files: Makefile (GOVULNCHECK_VERSION v1.11.0, OSV_SCANNER_IMAGE v2.8.0, target vuln), .github/workflows/ci.yml (job vuln); not run in implement (check, needs network); snapshot: 3ad4c2e |
| E76 | 2026-12-19 22:36 | implement | S16 started: docs made stale by the change |  |
| E77 | 2026-12-19 22:36 | implement | S16 done: docs made stale by the change | files: .ai-flow/docs/architecture.md (stack, layout, AD8, AD13, AD16, AD17, AD18), deploy.md (REDIS_URL, step 3b Upstash, vuln and Dependabot, OFF limits, auth_time/amr, branch protection), privacy-policy.md (Upstash, EN and PL), prd.md (section 15); snapshot: 3ad4c2e |
| E78 | 2026-12-19 22:36 | implement | lock released |  |
| E79 | 2026-12-19 22:37 | implement | Decision: headroom: show |  |
| E80 | 2026-12-19 22:37 | implement | headroom | requests +108 (107 compressed, 11 not); tokens removed 162903 (avg 1.1%); cost with $4.21, saved $40.92 (compression $0.65, cache $40.27), without $45.13; cache-read tokens 21193900 (lifetime diff) |
| E81 | 2026-12-19 22:37 | implement | finished | steps done 16, left 0 |
