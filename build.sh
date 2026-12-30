#!/usr/bin/env bash
set -e
SURL="${SUPABASE_URL:-$NEXT_PUBLIC_SUPABASE_URL}"
SKEY="${SUPABASE_ANON_KEY:-$NEXT_PUBLIC_SUPABASE_ANON_KEY}"
./flutter/bin/flutter config --enable-web
./flutter/bin/flutter build web --release \
  --dart-define=SUPABASE_URL="$SURL" \
  --dart-define=SUPABASE_ANON_KEY="$SKEY"
