#!/usr/bin/env bash
# Builds the web app for the emulators, starts them, serves the app and runs the
# two-browser test. Screenshots go to $SHOTS (default: app/e2e/shots).
#   app/e2e/run.sh
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
SHOTS="${SHOTS:-$APP/e2e/shots}"; mkdir -p "$SHOTS"
(cd "$APP" && flutter build web --no-web-resources-cdn --no-wasm-dry-run \
  --dart-define=FIREBASE_EMULATOR=127.0.0.1 -o build/web-emulator)
(cd "$APP/../firebase/functions" && npm ci --silent && npm run build --silent && node scripts/dev-secrets.cjs)
(cd "$APP/e2e" && npm ci --silent)
EMULATORS=auth,firestore,storage,functions "$APP/../firebase/emulate.sh" \
  "python3 -m http.server 8091 --bind 127.0.0.1 -d '$APP/build/web-emulator' >/dev/null 2>&1 & sleep 1; \
   cd '$APP/e2e' && SHOTS='$SHOTS' npm test"
