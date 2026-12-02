#!/usr/bin/env bash
# Builds the JJGoogleSignIn Android plugin and drops the AAR into
# addons/jj_google_sign_in/bin/, where the export plugin picks it up.
#
#   tools/android-plugins/build_google_sign_in.sh
#
# Needs: Godot 4.7.2 export templates (for godot-lib and the Gradle wrapper),
# JDK 17 and the Android SDK. Defaults match the paths in Godot's editor
# settings on this machine; override with GODOT_TEMPLATES, JAVA_HOME, ANDROID_HOME.
# The first run downloads Gradle and the Android/Google libraries.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PLUGIN="$ROOT/tools/android-plugins/jj-google-sign-in"
OUT="$ROOT/addons/jj_google_sign_in/bin"
TEMPLATES="${GODOT_TEMPLATES:-$HOME/.local/share/godot/export_templates/4.7.2.stable}"
ZIP="$TEMPLATES/android_source.zip"
export JAVA_HOME="${JAVA_HOME:-$HOME/.local/opt/jdk17}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"

[[ -f "$ZIP" ]] || { echo "Missing $ZIP (install the Godot 4.7.2 export templates)"; exit 1; }
[[ -x "$JAVA_HOME/bin/java" ]] || { echo "No JDK at $JAVA_HOME (set JAVA_HOME)"; exit 1; }
[[ -d "$ANDROID_HOME/platforms" ]] || { echo "No Android SDK at $ANDROID_HOME (set ANDROID_HOME)"; exit 1; }

cd "$PLUGIN"
# godot-lib to compile against, and the same Gradle wrapper Godot's template uses.
mkdir -p libs
unzip -o -q -j "$ZIP" 'libs/debug/godot-lib.template_debug.aar' -d libs
unzip -o -q "$ZIP" 'gradlew' 'gradle/wrapper/*' -d .
chmod +x gradlew
echo "sdk.dir=$ANDROID_HOME" > local.properties

./gradlew --no-daemon --quiet assembleRelease

mkdir -p "$OUT"
cp build/outputs/aar/jj-google-sign-in-release.aar "$OUT/jj-google-sign-in-release.aar"
echo "Built $OUT/jj-google-sign-in-release.aar"
