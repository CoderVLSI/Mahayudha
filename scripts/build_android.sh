#!/usr/bin/env bash
set -euo pipefail

# Build Mahayudha Android APK using Godot 4.3 headless export.
# Defaults to --debug APK (uses debug keystore). Pass --release for release APK
# (requires GODOT_ANDROID_KEYSTORE_RELEASE, *_USER, and *_PASSWORD env vars).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PROJECT_DIR="${REPO_ROOT}/godot"
OUT_DIR="${REPO_ROOT}/dist/android"
OUT_APK="${OUT_DIR}/Mahayudha.apk"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates/4.3.stable"
MODE="debug"

for arg in "$@"; do
  case "$arg" in
    --release) MODE="release" ;;
    --debug) MODE="debug" ;;
    -h|--help)
      echo "Usage: $0 [--debug|--release]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      exit 1
      ;;
  esac
done

GODOT_BIN="$(command -v godot4 || command -v godot || echo "${HOME}/.local/bin/godot4")"
if [ ! -x "$GODOT_BIN" ]; then
  echo "ERROR: Godot 4 not found. Run ./scripts/setup_tools.sh first." >&2
  exit 1
fi

if [ ! -f "${TEMPLATE_DIR}/android_${MODE}.apk" ]; then
  echo "ERROR: Godot 4.3 Android ${MODE} export template missing at ${TEMPLATE_DIR}/android_${MODE}.apk" >&2
  echo "Run: ./scripts/setup_tools.sh --with-templates" >&2
  exit 1
fi

if [ -z "${ANDROID_HOME:-}" ] || [ ! -d "${ANDROID_HOME}" ]; then
  echo "ERROR: ANDROID_HOME is not set or does not exist." >&2
  echo "Install Android SDK command-line tools, platform-tools, build-tools;34.0.0, and platforms;android-34." >&2
  exit 1
fi

if ! command -v java >/dev/null 2>&1; then
  echo "ERROR: Java (JDK 17 or 21) is required for Android APK signing." >&2
  exit 1
fi

if [ "$MODE" = "debug" ]; then
  DEBUG_KEYSTORE="${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-${GODOT_ANDROID_KEYSTORE_DEBUG:-${HOME}/.android/debug.keystore}}"
  if [ ! -f "$DEBUG_KEYSTORE" ]; then
    mkdir -p "$(dirname "$DEBUG_KEYSTORE")"
    echo "==> Generating debug keystore at ${DEBUG_KEYSTORE}..."
    keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android \
      -keystore "$DEBUG_KEYSTORE" -storepass android \
      -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -keysize 2048
  fi
  export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$DEBUG_KEYSTORE"
  export GODOT_ANDROID_KEYSTORE_DEBUG_USER="${GODOT_ANDROID_KEYSTORE_DEBUG_USER:-androiddebugkey}"
  export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="${GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD:-android}"
else
  RELEASE_KEYSTORE="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-${GODOT_ANDROID_KEYSTORE_RELEASE:-}}"
  if [ -z "$RELEASE_KEYSTORE" ] || [ ! -f "$RELEASE_KEYSTORE" ]; then
    echo "ERROR: Release build requires GODOT_ANDROID_KEYSTORE_RELEASE_PATH pointing to a valid keystore." >&2
    exit 1
  fi
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$RELEASE_KEYSTORE"
fi

mkdir -p "$OUT_DIR"

echo "==> Importing/validating Godot project..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --quit

if [ "$MODE" = "debug" ]; then
  echo "==> Exporting Android DEBUG APK to ${OUT_APK}..."
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-debug "Android" "$OUT_APK"
else
  echo "==> Exporting Android RELEASE APK to ${OUT_APK}..."
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Android" "$OUT_APK"
fi

echo "==> Done: ${OUT_APK}"
ls -lh "$OUT_APK"
