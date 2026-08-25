#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
FLUTTER="${OPEN_DEX_FLUTTER:-$ROOT/../open-android-dex-tools/flutter/bin/flutter}"

if [[ ! -x "$FLUTTER" ]]; then
  printf 'texture_bench failed: Flutter executable not found at %s\n' "$FLUTTER" >&2
  exit 2
fi
if ! command -v ffmpeg >/dev/null 2>&1; then
  printf 'texture_bench failed: ffmpeg is not installed\n' >&2
  exit 2
fi

cd "$ROOT/apps/desktop"
exec timeout --signal=TERM --kill-after=5s 45s \
  "$FLUTTER" run --debug --no-pub -d linux \
  -t lib/bootstrap/texture_bench.dart
