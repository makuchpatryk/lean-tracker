#!/bin/sh
# NFR-003: time of the first request to /v1/health after Cloud Run has scaled to zero; it must be 3 s or less.
# Run by `make cold-start` inside the curl image. Cloud Run scales an idle service to zero after about 15 minutes, so wait
# that long after the last request, or let the script wait: IDLE_WAIT_SECONDS=900.
# API_BASE_URL  the Cloud Run URL
set -eu

: "${API_BASE_URL:?API_BASE_URL is required}"
limit=3

if [ -n "${IDLE_WAIT_SECONDS:-}" ]; then
  echo "waiting ${IDLE_WAIT_SECONDS}s for the service to scale to zero"
  sleep "$IDLE_WAIT_SECONDS"
fi

# The health check pings the database too, so this is the whole cold path: container start, pool, query.
result=$(curl --silent --show-error --output /dev/null --write-out '%{http_code} %{time_total}' \
  "${API_BASE_URL%/}/v1/health")
code=${result% *}
seconds=${result#* }
echo "first request: HTTP $code in ${seconds}s (limit ${limit}s)"
[ "$code" = "200" ] || { echo "FAIL: health check did not answer 200" >&2; exit 1; }
awk -v t="$seconds" -v l="$limit" 'BEGIN { exit !(t <= l) }' || { echo "FAIL: cold start is slower than ${limit}s" >&2; exit 1; }
echo "ok"
