#!/bin/sh
# Print the application id of a platform ("android" or "ios") and fail while it is still the placeholder
# (io.github.example.*). The first upload to a store fixes the id for good, so the workflow build-mobile.yml calls this first.
set -eu

case "${1:-}" in
  android) id=$(sed -n 's/^[[:space:]]*applicationId = "\(.*\)"$/\1/p' apps/mobile/android/app/build.gradle.kts | head -n 1) ;;
  ios) id=$(sed -n 's/^[[:space:]]*PRODUCT_BUNDLE_IDENTIFIER = \(.*\);$/\1/p' apps/mobile/ios/Runner.xcodeproj/project.pbxproj | grep -v 'RunnerTests$' | head -n 1) ;;
  *) echo "usage: app-id.sh android|ios" >&2; exit 2 ;;
esac

[ -n "$id" ] || { echo "app-id: no $1 application id found" >&2; exit 1; }
case "$id" in
  *example*) echo "app-id: the $1 application id is still the placeholder ($id); set the real one first (deploy.md, step 'App identifier')" >&2; exit 1 ;;
esac
echo "$id"
