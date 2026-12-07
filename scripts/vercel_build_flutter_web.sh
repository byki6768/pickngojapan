#!/usr/bin/env bash
# Vercel build entry for Flutter web (apps/mobile).
# Requires env: SUPABASE_ANON_KEY (and optional SUPABASE_URL).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

FLUTTER_CHANNEL="${FLUTTER_CHANNEL:-stable}"
FLUTTER_DIR="${FLUTTER_DIR:-$ROOT/.vercel-flutter}"

if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  echo "Cloning Flutter ($FLUTTER_CHANNEL)..."
  rm -rf "$FLUTTER_DIR"
  git clone https://github.com/flutter/flutter.git \
    --depth 1 \
    -b "$FLUTTER_CHANNEL" \
    "$FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"
flutter --version
flutter config --no-analytics --enable-web
flutter precache --web

cd "$ROOT/apps/mobile"
flutter pub get

SUPABASE_URL_VALUE="${SUPABASE_URL:-https://tkbgiirndrzozjyhszmg.supabase.co}"
if [ -z "${SUPABASE_ANON_KEY:-}" ]; then
  echo "ERROR: SUPABASE_ANON_KEY must be set in Vercel Project Environment Variables." >&2
  exit 1
fi

flutter build web --release \
  --dart-define="SUPABASE_URL=${SUPABASE_URL_VALUE}" \
  --dart-define="SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}"

echo "Flutter web build ready at apps/mobile/build/web"
