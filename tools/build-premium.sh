#!/usr/bin/env bash
set -euo pipefail
: "${KAGYI_API:?Worker HTTPS origin required}" "${KAGYI_PUBLIC_KEY:?Public SPKI required}"
: "${KAGYI_UPLOAD_KEYSTORE:?Upload keystore required}" "${KAGYI_STORE_PASSWORD:?}" "${KAGYI_KEY_PASSWORD:?}" "${KAGYI_KEY_ALIAS:?}"
[[ "$KAGYI_API" =~ ^https://[a-zA-Z0-9.-]+$ && -f "$KAGYI_UPLOAD_KEYSTORE" ]]
printf '%s' "$KAGYI_PUBLIC_KEY" | openssl base64 -d -A | openssl rsa -pubin -inform DER -noout
unset KA_GYI_PREMIUM_PREVIEW
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build appbundle --release --dart-define=KAGYI_API="$KAGYI_API" --dart-define=KAGYI_PUBLIC_KEY="$KAGYI_PUBLIC_KEY"
bundle=build/app/outputs/bundle/release/app-release.aab
jarsigner -verify "$bundle" | grep -F 'jar verified'
