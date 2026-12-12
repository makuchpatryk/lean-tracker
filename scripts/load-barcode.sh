#!/bin/sh
# NFR-001: p95 of the barcode lookup on the hosted API, measured with k6 (run by `make load-barcode`).
# API_BASE_URL  the Cloud Run URL, e.g. https://lean-tracker-api-xxxx.a.run.app
# API_TOKEN     an access token of a test user (deploy.md says how to get one); it expires after an hour and is never stored
# Optional: BARCODES (comma separated), VUS (default 5), DURATION (default 30s).
# K6_IMAGE is set by the Makefile.
set -eu

: "${API_BASE_URL:?API_BASE_URL is required}"
: "${API_TOKEN:?API_TOKEN is required}"
: "${K6_IMAGE:?K6_IMAGE is required (run it through make load-barcode)}"

exec docker run --rm -e API_BASE_URL -e API_TOKEN -e BARCODES -e VUS -e DURATION \
  -v "$(cd "$(dirname "$0")" && pwd)":/scripts:ro "$K6_IMAGE" run /scripts/load-barcode.js
