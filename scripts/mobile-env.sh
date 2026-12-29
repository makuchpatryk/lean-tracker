#!/bin/sh
# Write apps/mobile/env/local.json (the --dart-define-from-file of the app) from the root .env, so the ports of the local
# stack live in one place. Every value: the environment first, then .env, then the default. Run from the repo root
# (`make mobile-env`). The file is git-ignored; it holds only the address of the API, nothing secret.
set -eu

val() { # name default
  eval "v=\${$1:-}"
  [ -n "$v" ] || v=$(sed -n "s/^$1=//p" .env 2>/dev/null | tail -n 1)
  printf '%s' "${v:-$2}"
}

host=$(val MOBILE_HOST 127.0.0.1)
out=apps/mobile/env/local.json

mkdir -p "$(dirname "$out")"
printf '{\n  "API_BASE_URL": "http://%s:%s"\n}\n' "$host" "$(val PORT 8080)" > "$out"
echo "wrote $out"
