#!/bin/sh
# Write apps/mobile/env/local.json (the --dart-define-from-file of the app) from the root .env, so the ports of the local
# stack live in one place. Every value: the environment first, then .env, then the default. Run from the repo root
# (`make mobile-env`). The file is git-ignored; it holds nothing secret (the local Auth does not check the public key).
set -eu

val() { # name default
  eval "v=\${$1:-}"
  [ -n "$v" ] || v=$(sed -n "s/^$1=//p" .env 2>/dev/null | tail -n 1)
  printf '%s' "${v:-$2}"
}

host=$(val MOBILE_HOST 127.0.0.1)
out=apps/mobile/env/local.json

mkdir -p "$(dirname "$out")"
printf '{\n  "AUTH_PROVIDER": "%s",\n  "AUTH_URL": "http://%s:%s",\n  "AUTH_PUBLIC_KEY": "%s",\n  "API_BASE_URL": "http://%s:%s"\n}\n' \
  "$(val AUTH_PROVIDER supabase)" \
  "$host" "$(val AUTH_GATEWAY_PORT 54321)" \
  "$(val MOBILE_AUTH_PUBLIC_KEY local-anon-key-any-non-empty)" \
  "$host" "$(val PORT 8080)" > "$out"
echo "wrote $out"
