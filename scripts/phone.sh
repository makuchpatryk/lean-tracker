#!/bin/sh
# Run the app on a USB phone against the local stack: find adb and the phone, forward the API and Auth ports to the
# laptop (`adb reverse`), then `flutter run`. Run from the repo root (`make phone` also starts the backend first).
# The rules vanish when the cable is unplugged or the phone restarts, so this runs on every start.
#   sh scripts/phone.sh [SERIAL]     SERIAL, or ANDROID_SERIAL, picks one phone when several are connected
#   REVERSE_ONLY=1 sh scripts/phone.sh   only set the forwarding, do not start flutter
set -eu

val() { # name default: the environment first, then .env, then the default
  eval "v=\${$1:-}"
  [ -n "$v" ] || v=$(sed -n "s/^$1=//p" .env 2>/dev/null | tail -n 1)
  printf '%s' "${v:-$2}"
}

if ! command -v adb >/dev/null 2>&1; then
  sdk=${ANDROID_HOME:-$HOME/Android/Sdk}
  [ -x "$sdk/platform-tools/adb" ] && PATH="$sdk/platform-tools:$PATH"
fi
command -v adb >/dev/null 2>&1 || { echo "adb not found: add Android platform-tools to PATH or set ANDROID_HOME" >&2; exit 1; }

serial=${1:-${ANDROID_SERIAL:-}}
if [ -z "$serial" ]; then
  # Phones in state "device"; an emulator is skipped so a running one does not hide the cable.
  serial=$(adb devices | awk '$2 == "device" && $1 !~ /^emulator-/ { print $1; exit }')
fi
if [ -z "$serial" ]; then
  echo "No phone ready. Connect it with a data cable, unlock it, enable USB debugging and accept the prompt." >&2
  adb devices >&2
  exit 1
fi
echo "phone: $serial"

api=$(val PORT 8080)
auth=$(val AUTH_GATEWAY_PORT 54321)
adb -s "$serial" reverse "tcp:$api" "tcp:$api"
adb -s "$serial" reverse "tcp:$auth" "tcp:$auth"
adb -s "$serial" reverse --list

[ -z "${REVERSE_ONLY:-}" ] || exit 0

sh scripts/mobile-env.sh
cd apps/mobile
exec flutter run -d "$serial" --dart-define-from-file=env/local.json
