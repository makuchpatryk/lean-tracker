# Lean Tracker: every tool runs in a pinned Docker image, the repo is mounted at /work.
# Single source for tool versions; apps/api/Dockerfile and apps/api/go.mod follow GO_IMAGE.
GO_IMAGE       ?= golang:1.27.5-bookworm
GOLANGCI_IMAGE ?= golangci/golangci-lint:v2.16.0
FLUTTER_IMAGE  ?= ghcr.io/cirruslabs/flutter:3.44.0
GITLEAKS_IMAGE ?= ghcr.io/gitleaks/gitleaks:v8.30.1
# Known-vulnerability scan of the dependencies (target vuln): govulncheck runs inside GO_IMAGE, osv-scanner reads pubspec.lock.
GOVULNCHECK_VERSION ?= v1.11.0
OSV_SCANNER_IMAGE   ?= ghcr.io/google/osv-scanner:v2.8.1
# psql for the migration runner: the image of the local database in compose.yaml.
PSQL_IMAGE     ?= supabase/postgres:17.12.0.012
# Plain Postgres for the portability check (test-portable-schema): no Supabase roles, schemas or extras.
PORTABLE_PG_IMAGE ?= postgres:17.12
K6_IMAGE       ?= grafana/k6:1.8.3
CURL_IMAGE     ?= curlimages/curl:8.24.0
UID_GID        := $(shell id -u):$(shell id -g)

# Host ports: the environment or `make VAR=...` first, then .env (git-ignored, see .env.example; compose reads the same file),
# then the default (CI has no .env). Only the named keys are read, the rest of .env stays out of make.
env-file-value = $(shell sed -n 's/^$(1)=//p' .env 2>/dev/null | tail -n 1)
DB_HOST_PORT     := $(or $(DB_HOST_PORT),$(call env-file-value,DB_HOST_PORT),54322)
PORTABLE_PG_PORT := $(or $(PORTABLE_PG_PORT),$(call env-file-value,PORTABLE_PG_PORT),54323)
REDIS_HOST_PORT  := $(or $(REDIS_HOST_PORT),$(call env-file-value,REDIS_HOST_PORT),6379)

# Go tools run as the host user; caches live in the gitignored .cache/.
GO_RUN = docker run --rm --user $(UID_GID) -e HOME=/tmp \
  -e GOCACHE=/work/.cache/go-build -e GOMODCACHE=/work/.cache/go-mod -e GOLANGCI_LINT_CACHE=/work/.cache/golangci \
  -v $(CURDIR):/work -w /work/apps/api
# Flutter runs as root (the SDK cache in the image is root-owned) and hands files back to the host user.
# .cache/dartserver keeps the analyzer cache between runs: a repeat `flutter analyze` takes ~3 s instead of ~20 s.
FLUTTER_RUN = docker run --rm -e PUB_CACHE=/work/.cache/pub -v $(CURDIR):/work -v $(CURDIR)/.cache/dartserver:/root/.dartServer -w /work/apps/mobile $(FLUTTER_IMAGE) sh -c
FLUTTER_FIX = ; status=$$?; chown -R $(UID_GID) /work/apps/mobile /work/.cache/pub /root/.dartServer; exit $$status

.PHONY: mobile-env phone gen gen-go gen-dart schema-dump lint lint-go lint-dart types test test-go test-dart check check-go check-dart test-fast auth-keys service-role-key up down db-migrate db-reset test-go-db run-api sync-contract check-contract secret-scan vuln db-migrate-remote test-migrate-remote test-portable-schema load-barcode cold-start gcp-observability

gen: gen-go gen-dart
lint: lint-go lint-dart
test: test-go test-dart

# Quick loop: `make test-dart T=test/diary` or `make test-go T=./modules/settings/...` runs one package.
# T is relative to the app (apps/mobile for Dart, apps/api for Go); empty means everything.
#
# `make -j2 check` runs Go and Flutter side by side. Go lint and tests share no state with Flutter.
# Flutter lint and tests both run `pub get` and chown apps/mobile, so check-dart runs them one after the other.
check: check-go check-dart
check-go: lint-go test-go
check-dart:
	$(MAKE) lint-dart
	$(MAKE) test-dart

# The API owns the contract; the mobile app keeps a committed copy (D-70).
sync-contract:
	cp apps/api/openapi.yaml apps/mobile/openapi.yaml

check-contract:
	@cmp -s apps/api/openapi.yaml apps/mobile/openapi.yaml || { echo "apps/mobile/openapi.yaml differs from apps/api/openapi.yaml: run make sync-contract"; exit 1; }

# Secret scan of the whole git history (config: .gitleaks.toml). Findings are redacted in the output.
# The repo is mounted read-only; in CI the checkout needs `fetch-depth: 0`, or only the last commit is scanned.
secret-scan:
	docker run --rm -v $(CURDIR):/repo:ro -w /repo $(GITLEAKS_IMAGE) git --config .gitleaks.toml --redact --no-banner .

# Known vulnerabilities in the dependencies (SEC5): govulncheck on the Go module (it fails only for a vulnerable
# function the code can reach) and osv-scanner on the Dart lockfile. Needs the network; the CI job `vuln` runs it.
vuln:
	$(GO_RUN) $(GO_IMAGE) go run golang.org/x/vuln/cmd/govulncheck@$(GOVULNCHECK_VERSION) ./...
	docker run --rm -v $(CURDIR)/apps/mobile/pubspec.lock:/pubspec.lock:ro $(OSV_SCANNER_IMAGE) scan source --lockfile /pubspec.lock

gen-go:
	$(GO_RUN) $(GO_IMAGE) go generate ./gen/...

gen-dart:
	$(FLUTTER_RUN) 'flutter pub get && flutter gen-l10n && dart run swagger_parser && dart run build_runner build --delete-conflicting-outputs && dart run drift_dev schema generate drift_schemas test/app/generated_migrations $(FLUTTER_FIX)'

# Run after bumping schemaVersion in lib/app/database.dart: writes drift_schemas/drift_schema_v<N>.json (committed; migration tests build on it).
schema-dump:
	$(FLUTTER_RUN) 'flutter pub get && dart run drift_dev schema dump lib/app/database.dart drift_schemas $(FLUTTER_FIX)'

lint-go:
	$(GO_RUN) $(GOLANGCI_IMAGE) golangci-lint run ./...

test-go:
	$(GO_RUN) $(GO_IMAGE) go test -count=1 $(or $(T),./...)

# dart format checks every hand-written Dart file of lib/ and test/, so a new module is covered without a list. Left out:
# generated code (lib/gen, lib/l10n, *.drift.dart, test/app/generated_migrations), the same as analysis_options.yaml excludes.
DART_FORMAT_FILES = $$(find lib test \( -path lib/gen -o -path lib/l10n -o -path test/app/generated_migrations \) -prune -o -name "*.dart" ! -name "*.drift.dart" -print)

lint-dart:
	$(FLUTTER_RUN) 'flutter pub get && dart format --output=none --set-exit-if-changed $(DART_FORMAT_FILES) && flutter analyze --fatal-infos $(FLUTTER_FIX)'

test-dart:
	$(FLUTTER_RUN) 'flutter test $(T) $(FLUTTER_FIX)'

# Types: the Go vet and the Dart analyzer, the same type checks lint runs, on their own for the checkers skill.
types:
	$(GO_RUN) $(GO_IMAGE) go vet ./...
	$(FLUTTER_RUN) 'flutter pub get && flutter analyze --fatal-infos $(FLUTTER_FIX)'

# Inner loop: Dart unit tests only, widget tests (tag `widget`, see apps/mobile/dart_test.yaml) skipped.
test-fast:
	$(FLUTTER_RUN) 'flutter test --no-pub --exclude-tags widget $(FLUTTER_FIX)'

# Write apps/mobile/env/local.json from the root .env (PORT, MOBILE_HOST); see scripts/mobile-env.sh.
mobile-env:
	sh scripts/mobile-env.sh

# Run the app on a USB phone: start the backend, forward the API port over the cable and `flutter run`; see scripts/phone.sh.
# `make phone SERIAL=<serial>` picks a phone when several are connected.
phone: up run-api
	sh scripts/phone.sh $(SERIAL)

# The local GoTrue signing key (PRD D-71): created once in the git-ignored .cache/, never overwritten.
auth-keys:
	@test -f .cache/auth/jwt-keys.json || $(GO_RUN) $(GO_IMAGE) go run ./cmd/devjwk -out /work/.cache/auth/jwt-keys.json

# A service-role token signed with that key (FR-016): the API sends it to the local Auth admin API to delete a user.
# Rewritten on every run; the signing key stays the same, so a token the API already uses keeps working.
service-role-key: auth-keys
	$(GO_RUN) $(GO_IMAGE) go run ./cmd/devjwk -keys /work/.cache/auth/jwt-keys.json -service-role /work/.cache/auth/service-role.jwt

up: auth-keys
	docker compose --profile auth up -d --wait db redis auth auth-gateway mailpit

down:
	docker compose --profile app --profile auth down

# Apply every migration in name order with the psql command $(1), which reads the SQL on stdin; stops at the first failure.
apply-migrations = for f in apps/api/db/migrations/*.sql; do echo "apply $$f"; $(1) < $$f || exit 1; done

# Start an empty Postgres and apply every migration in order. It fails on a database that already has them
# (`create sequence`), so locally run `make db-reset` first or `docker compose down -v`; in CI the database is always fresh.
db-migrate:
	docker compose up -d --wait db redis
	$(call apply-migrations,docker compose exec -T db psql -v ON_ERROR_STOP=1 -U postgres -d postgres -f -)

# Hosted database (Supabase): apply apps/api/db/migrations through scripts/migrate-remote.sh. DATABASE_URL comes from the
# environment (the pooler URL in session mode; never write it into a file). --network host lets psql reach a local server too.
PSQL_RUN = docker run --rm --network host -e DATABASE_URL -e MIGRATIONS_DIR -e TEST_ADMIN_URL -v $(CURDIR):/work:ro -w /work --entrypoint sh $(PSQL_IMAGE)

db-migrate-remote:
	$(PSQL_RUN) scripts/migrate-remote.sh

# Test of the runner on the local Postgres (`make up` or `make db-migrate` first); needs Linux like test-go-db.
test-migrate-remote:
	TEST_ADMIN_URL=postgres://postgres:postgres@localhost:$(DB_HOST_PORT)/postgres $(PSQL_RUN) scripts/test-migrate-remote.sh

# NFR measurements on the hosted API (API_BASE_URL and, for load-barcode, API_TOKEN come from the environment; see deploy.md).
load-barcode:
	K6_IMAGE=$(K6_IMAGE) scripts/load-barcode.sh

cold-start:
	docker run --rm -e API_BASE_URL -e IDLE_WAIT_SECONDS -v $(CURDIR)/scripts:/scripts:ro --entrypoint sh $(CURL_IMAGE) /scripts/cold-start.sh

# Logs and alerts of the hosted API (AD23): the owner runs it with their own gcloud login, so it is not in Docker. Needs
# GCP_PROJECT_ID, GCP_REGION, CLOUD_RUN_SERVICE and ALERT_EMAIL in the environment; see deploy.md. Safe to repeat.
gcp-observability:
	sh scripts/gcp-observability.sh

# Local data is disposable: drop the volumes, migrate an empty Postgres, then start the auth stack (it runs after our migrations).
db-reset:
	docker compose --profile app --profile auth down -v
	$(MAKE) db-migrate
	$(MAKE) up

# Go tests against the migrated local Postgres (`make db-migrate` first); the same in CI. REQUIRE_TEST_DB=1 turns a missing
# database into a failure instead of a skip. --network host reaches the published port, so this needs Linux (CI and a Linux dev
# host), not Docker Desktop. The password is the local one from compose.yaml, not a secret.
test-go-db:
	$(GO_RUN) --network host -e REQUIRE_TEST_DB=1 -e 'TEST_DATABASE_URL=postgres://postgres:postgres@localhost:$(DB_HOST_PORT)/postgres?sslmode=disable' -e 'TEST_REDIS_URL=redis://localhost:$(REDIS_HOST_PORT)' $(GO_IMAGE) go test -count=1 $(or $(T),./...)

# Portability check (AD19): every migration and the Go DB tests on the official Postgres image, which has none of
# Supabase's roles, schemas or extras (pg_trgm ships with it). A throwaway container on its own port, removed at the end
# even when a step fails. The local data is not touched. Needs Linux like test-go-db; runs in CI (job test-db).
PORTABLE_PG_NAME := lean-tracker-portable-pg

test-portable-schema:
	docker compose up -d --wait redis
	@docker rm -f $(PORTABLE_PG_NAME) >/dev/null 2>&1 || true
	set -e; trap 'docker rm -f $(PORTABLE_PG_NAME) >/dev/null' EXIT; \
	docker run -d --name $(PORTABLE_PG_NAME) -e POSTGRES_PASSWORD=postgres -p 127.0.0.1:$(PORTABLE_PG_PORT):5432 $(PORTABLE_PG_IMAGE) >/dev/null; \
	ready=0; for i in $$(seq 60); do docker exec $(PORTABLE_PG_NAME) pg_isready -q -U postgres -h localhost && { ready=1; break; }; sleep 1; done; \
	[ $$ready = 1 ] || { echo "postgres did not start"; exit 1; }; \
	$(call apply-migrations,docker exec -i $(PORTABLE_PG_NAME) psql -q -v ON_ERROR_STOP=1 -U postgres -d postgres -f -); \
	$(GO_RUN) --network host -e REQUIRE_TEST_DB=1 -e 'TEST_DATABASE_URL=postgres://postgres:postgres@localhost:$(PORTABLE_PG_PORT)/postgres?sslmode=disable' -e 'TEST_REDIS_URL=redis://localhost:$(REDIS_HOST_PORT)' $(GO_IMAGE) go test -count=1 $(or $(T),./...)

# The API needs the auth admin key and the auth secret key: an exported AUTH_ADMIN_KEY or AUTH_SECRET_KEY wins,
# otherwise the local service-role token is used for both (the local Auth does not check the secret key).
run-api: service-role-key
	AUTH_ADMIN_KEY="$${AUTH_ADMIN_KEY:-$$(cat .cache/auth/service-role.jwt)}" \
	AUTH_SECRET_KEY="$${AUTH_SECRET_KEY:-$$(cat .cache/auth/service-role.jwt)}" docker compose --profile app up --build -d --wait
