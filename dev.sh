#!/usr/bin/env bash
# Jetang Jetong dev helper.
#
#   ./dev.sh run [id|en]    run the game (optional: force the language)
#   ./dev.sh title [id|en]  run the game, starting at the title screen
#   ./dev.sh editor         open the Godot editor
#   ./dev.sh all            build models + assets, import, test
#   ./dev.sh build          build models + assets only
#   ./dev.sh import         re-import the project only
#   ./dev.sh test           parse check + smoke test (+ gdUnit4 when installed)
#   ./dev.sh apk            build the Android debug APK (also copied to Windows Downloads)
#   ./dev.sh phone          build the APK, install it on the phone over adb, launch it
#   ./dev.sh pair IP:PORT CODE   pair a phone for wireless debugging (Android 11+)
#   ./dev.sh connect IP:PORT     connect to a paired phone
#
# Godot is found from $GODOT, then `godot` on PATH, then ~/.local/bin/godot.
# Blender (for assets/models/src/*.blend -> assets/models/*.glb) from $BLENDER,
# then `blender` on PATH; without it the model step is skipped.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
ok() { printf '\033[1;32m ok\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m  !\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31mFAIL\033[0m %s\n' "$*"; exit 1; }

find_godot() {
  if [[ -n "${GODOT:-}" ]]; then echo "$GODOT"; return; fi
  if command -v godot >/dev/null 2>&1; then command -v godot; return; fi
  if [[ -x "$HOME/.local/bin/godot" ]]; then echo "$HOME/.local/bin/godot"; return; fi
  fail "Godot not found. Install Godot 4.7.2 or set GODOT=/path/to/godot"
}

find_blender() {
  if [[ -n "${BLENDER:-}" ]]; then echo "$BLENDER"; return; fi
  command -v blender 2>/dev/null || true
}

GODOT_BIN="$(find_godot)"

# The game follows the system language, like it follows the phone's. WSL is
# usually "C" (shown as English); "id" / "en" pretend to be that phone.
# Only Godot gets the locale (via env), so bash does not warn when the locale
# is not installed in WSL.
LANG_ENV=()
apply_lang() {
  case "${1:-}" in
    id) LANG_ENV=(LANG=id_ID.UTF-8 LC_ALL=id_ID.UTF-8); say "Language: Indonesian" ;;
    en) LANG_ENV=(LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8); say "Language: English" ;;
    "") say "Language: system (${LC_ALL:-${LANG:-C}}); use 'id' or 'en' to choose" ;;
    *) fail "unknown language '$1' (use id or en)" ;;
  esac
}

cmd_run() {
  apply_lang "${1:-}"
  say "Running Jetang Jetong"
  exec env "${LANG_ENV[@]}" "$GODOT_BIN" --path .
}

cmd_title() {
  apply_lang "${1:-}"
  say "Running Jetang Jetong from the title screen"
  exec env "${LANG_ENV[@]}" "$GODOT_BIN" --path . -- --boot-start=title
}

cmd_editor() {
  say "Opening the Godot editor"
  exec "$GODOT_BIN" --path . -e
}

build_models() {
  say "Models: assets/models/src/*.blend -> assets/models/*.glb"
  shopt -s nullglob
  local blends=(assets/models/src/*.blend)
  shopt -u nullglob
  if (( ${#blends[@]} == 0 )); then
    warn "no .blend files in assets/models/src/ yet, skipped"
    return
  fi
  local blender
  blender="$(find_blender)"
  if [[ -z "$blender" ]]; then
    warn "Blender not found (set BLENDER=/path/to/blender), skipped ${#blends[@]} file(s)"
    return
  fi
  mkdir -p assets/models
  for f in "${blends[@]}"; do
    local out="assets/models/$(basename "${f%.blend}").glb"
    "$blender" -b "$f" --python-expr \
      "import bpy; bpy.ops.export_scene.gltf(filepath=r'$ROOT/$out', export_format='GLB', export_apply=True)" \
      >/dev/null || fail "Blender export failed: $f"
    ok "$out"
  done
}

build_assets() {
  say "Loading backgrounds (SVG)"
  python3 -I tools/asset-pipeline/make_loading_backgrounds.py >/dev/null
  ok "assets/images/loading/*.svg"

  say "Boot audio (studio sting + title loop)"
  python3 -I tools/asset-pipeline/make_boot_audio.py >/dev/null
  ok "assets/audio/*.wav"

  say "Logo with transparent background"
  "$GODOT_BIN" --headless --path . -s res://tools/asset-pipeline/key_logo_background.gd -- \
    res://assets/images/logo/jetang_jetong_logo.png \
    res://assets/images/logo/jetang_jetong_logo_clear.png 2>&1 | grep -q "err 0" \
    || fail "logo keying failed"
  ok "assets/images/logo/jetang_jetong_logo_clear.png"

  say "App icons from the wordmark"
  "$GODOT_BIN" --headless --path . -s res://tools/asset-pipeline/make_app_icon.gd 2>&1 \
    | grep -c "err 0" | grep -qx 3 || fail "app icon build failed"
  ok "assets/images/logo/app_icon*.png"
}

cmd_build() {
  build_models
  build_assets
}

cmd_import() {
  say "Importing project"
  local log
  log="$("$GODOT_BIN" --headless --path . --import 2>&1 || true)"
  if grep -E "^(ERROR|SCRIPT ERROR)" <<<"$log"; then
    fail "import reported errors"
  fi
  ok "import clean"
}

cmd_test() {
  say "Parse check (src/)"
  mapfile -t scripts < <(find src -name '*.gd' | sort | sed 's|^|res://|')
  local out
  out="$("$GODOT_BIN" --headless --path . -s res://.claude/scripts/godot-parse-check.gd -- "${scripts[@]}" 2>&1)" \
    || { echo "$out" | grep -v '^Godot'; fail "parse check"; }
  ok "${#scripts[@]} scripts parse"

  say "Smoke test (boot, studio logo into the title, then quit)"
  out="$(timeout 60 "$GODOT_BIN" --headless --path . -s res://tools/smoke_boot.gd -- 7 2>&1 || true)"
  if grep -E "SCRIPT ERROR|^ERROR|^WARNING" <<<"$out"; then
    fail "smoke test: errors during boot or exit"
  fi
  grep -q "smoke: ran" <<<"$out" || fail "smoke test: did not run to the end"
  ok "boots and quits without errors"

  if [[ -f addons/gdUnit4/bin/GdUnitCmdTool.gd ]]; then
    say "Unit tests (gdUnit4)"
    "$GODOT_BIN" --headless -s -d --remote-debug tcp://127.0.0.1:0 \
      res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode \
      || fail "unit tests"
    ok "unit tests pass"
  else
    warn "gdUnit4 not installed (run /test-setup), unit tests skipped"
  fi
}

cmd_all() {
  cmd_build
  cmd_import
  cmd_test
  say "All done. Run the game with: ./dev.sh run"
}

ANDROID_SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
ADB="$ANDROID_SDK/platform-tools/adb"
# WSL cannot see USB devices; Windows' adb.exe can. Prefer it when present.
WIN_ADB="$(ls /mnt/c/Users/*/AppData/Local/Android/platform-tools/adb.exe 2>/dev/null | head -1 || true)"
if [[ -n "${ADB_BIN:-}" ]]; then ADB="$ADB_BIN"; elif [[ -n "$WIN_ADB" ]]; then ADB="$WIN_ADB"; fi

# adb.exe needs a Windows path for files.
adb_path() {
  if [[ "$ADB" == *.exe ]]; then wslpath -w "$1"; else echo "$1"; fi
}
APK="build/android/jetang-jetong-debug.apk"
PACKAGE="com.rahcreatives.jetangjetong"

GOOGLE_AAR="addons/jj_google_sign_in/bin/jj-google-sign-in-release.aar"

cmd_apk() {
  cmd_import
  if [[ ! -f "$GOOGLE_AAR" ]]; then
    say "Building the Google sign-in plugin"
    tools/android-plugins/build_google_sign_in.sh
  fi
  say "Exporting Android debug APK (Gradle build)"
  mkdir -p "$(dirname "$APK")"
  rm -f "$APK"
  # The Gradle build needs Godot's template in android/build (gitignored).
  local install=()
  [[ -d android/build ]] || install=(--install-android-build-template)
  local out
  out="$("$GODOT_BIN" --headless --path . "${install[@]}" --export-debug "Android" "$APK" 2>&1 || true)"
  if [[ ! -f "$APK" ]] || grep -E "^ERROR|SCRIPT ERROR" <<<"$out"; then
    echo "$out" | tail -20
    fail "APK export failed"
  fi
  ok "$APK ($(du -h "$APK" | cut -f1))"
  local win_dl
  win_dl="$(ls -d /mnt/c/Users/*/Downloads 2>/dev/null | grep -v -E 'Public|Default|All Users' | head -1 || true)"
  if [[ -n "$win_dl" ]]; then
    cp "$APK" "$win_dl/" && ok "copied to ${win_dl}/$(basename "$APK")"
  fi
}

cmd_phone() {
  [[ -x "$ADB" ]] || fail "adb not found at $ADB"
  cmd_apk
  local devices
  devices="$("$ADB" devices | tr -d '\r' | sed '1d' | grep -w device || true)"
  if [[ -z "$devices" ]]; then
    warn "no phone connected. Wireless: ./dev.sh pair IP:PORT CODE, then ./dev.sh connect IP:PORT"
    warn "or copy $APK to the phone and open it to install"
    exit 1
  fi
  say "Installing on $(echo "$devices" | head -1 | cut -f1)"
  "$ADB" install -r "$(adb_path "$ROOT/$APK")" | tail -1
  say "Launching"
  "$ADB" shell monkey -p "$PACKAGE" -c android.intent.category.LAUNCHER 1 >/dev/null
  ok "running on the phone"
}

cmd_pair() {
  [[ -n "${1:-}" && -n "${2:-}" ]] || fail "usage: ./dev.sh pair IP:PORT CODE (from Wireless debugging > Pair device with pairing code)"
  "$ADB" pair "$1" "$2"
}

cmd_connect() {
  [[ -n "${1:-}" ]] || fail "usage: ./dev.sh connect IP:PORT (the address shown on the Wireless debugging screen)"
  "$ADB" connect "$1"
  "$ADB" devices
}

usage() {
  sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
}

case "${1:-}" in
  run) cmd_run "${2:-}" ;;
  title) cmd_title "${2:-}" ;;
  editor) cmd_editor ;;
  all) cmd_all ;;
  build) cmd_build ;;
  import) cmd_import ;;
  test) cmd_test ;;
  apk) cmd_apk ;;
  phone) cmd_phone ;;
  pair) cmd_pair "${2:-}" "${3:-}" ;;
  connect) cmd_connect "${2:-}" ;;
  -h|--help|help|"") usage ;;
  *) usage; exit 1 ;;
esac
