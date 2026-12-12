#!/usr/bin/env bash
# Bakes assets/images/minigames/totem_crates.png from bake_totem_crates.html
# with Chrome's headless shell (Playwright's copy, or $CHROME).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
CHROME="${CHROME:-$(ls -d "$HOME"/.cache/ms-playwright/chromium_headless_shell-*/chrome-*/chrome-headless-shell 2>/dev/null | tail -1)}"
[[ -x "$CHROME" ]] || { echo "chrome-headless-shell not found; set CHROME" >&2; exit 1; }
OUT="$ROOT/assets/images/minigames/totem_crates.png"
"$CHROME" --headless --disable-gpu --allow-file-access-from-files --virtual-time-budget=8000 \
  --dump-dom "file://$HERE/bake_totem_crates.html" 2>/dev/null \
  | sed -n 's/.*data:image\/png;base64,\([^<]*\)<.*/\1/p' | base64 -d > "$OUT"
[[ -s "$OUT" ]] || { echo "bake failed: no image" >&2; exit 1; }
echo "baked $OUT"
