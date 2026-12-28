#!/usr/bin/env bash
set -euo pipefail

# Mahayudha repeatable tool setup script
# Installs Godot 4.3-stable (linux x86_64) into ~/.local/bin, Blender via apt-get,
# and optionally downloads Godot 4.3-stable export templates (--with-templates).

GODOT_VERSION="${GODOT_VERSION:-4.3-stable}"
GODOT_TEMPLATE_DIR_NAME="${GODOT_TEMPLATE_DIR_NAME:-4.3.stable}"
INSTALL_DIR="${HOME}/.local/bin"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates/${GODOT_TEMPLATE_DIR_NAME}"
WITH_TEMPLATES=0

for arg in "$@"; do
  case "$arg" in
    --with-templates) WITH_TEMPLATES=1 ;;
    -h|--help)
      echo "Usage: $0 [--with-templates]"
      echo "  --with-templates   Also download and install Godot ${GODOT_VERSION} export templates."
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      exit 1
      ;;
  esac
done

mkdir -p "$INSTALL_DIR"

echo "==> Checking Godot ${GODOT_VERSION}..."
if ! command -v godot4 >/dev/null 2>&1 && [ ! -x "${INSTALL_DIR}/godot4" ]; then
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  GODOT_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
  echo "Downloading ${GODOT_URL}..."
  curl -fSL -o "${TMP_DIR}/godot.zip" "$GODOT_URL"
  unzip -qo "${TMP_DIR}/godot.zip" -d "$TMP_DIR"
  mv "${TMP_DIR}/Godot_v${GODOT_VERSION}_linux.x86_64" "${INSTALL_DIR}/godot4"
  chmod +x "${INSTALL_DIR}/godot4"
  ln -sf "${INSTALL_DIR}/godot4" "${INSTALL_DIR}/godot"
fi

GODOT_BIN="$(command -v godot4 || echo "${INSTALL_DIR}/godot4")"
echo "Godot: $("$GODOT_BIN" --version)"

echo "==> Checking Blender..."
if ! command -v blender >/dev/null 2>&1; then
  if command -v apt-get >/dev/null 2>&1; then
    echo "Installing Blender via apt-get..."
    sudo apt-get update -qq
    sudo apt-get install -y -qq --no-install-recommends blender python3-numpy
  else
    echo "Blender not found and apt-get is unavailable. Please install Blender manually." >&2
    exit 1
  fi
fi
echo "Blender: $(blender --version | head -n 1)"

if [ "$WITH_TEMPLATES" -eq 1 ]; then
  echo "==> Checking Godot export templates (${GODOT_TEMPLATE_DIR_NAME})..."
  if [ ! -f "${TEMPLATE_DIR}/linux_release.x86_64" ] || [ ! -f "${TEMPLATE_DIR}/android_debug.apk" ]; then
    TMP_TPL="$(mktemp -d)"
    trap 'rm -rf "$TMP_TPL"' EXIT
    TPL_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
    echo "Downloading ${TPL_URL}..."
    curl -fSL -o "${TMP_TPL}/templates.tpz" "$TPL_URL"
    mkdir -p "$TEMPLATE_DIR"
    unzip -qo "${TMP_TPL}/templates.tpz" -d "$TMP_TPL"
    cp -a "${TMP_TPL}/templates/"* "$TEMPLATE_DIR/"
    echo "Export templates installed to: ${TEMPLATE_DIR}"
  else
    echo "Export templates already present at: ${TEMPLATE_DIR}"
  fi
fi

echo "==> Checking Java & Android SDK..."
if command -v java >/dev/null 2>&1; then
  echo "Java: $(java -version 2>&1 | head -n 1)"
else
  echo "Java: NOT FOUND (required for Android APK export)"
fi

if [ -n "${ANDROID_HOME:-}" ] && [ -d "${ANDROID_HOME}" ]; then
  echo "ANDROID_HOME: ${ANDROID_HOME}"
else
  echo "ANDROID_HOME: NOT SET (required for Android APK export)"
fi

case ":${PATH}:" in
  *":${INSTALL_DIR}:"*) ;;
  *)
    echo ""
    echo "NOTE: Add ${INSTALL_DIR} to your PATH to invoke 'godot' and 'godot4' directly:"
    echo "  export PATH=\"${INSTALL_DIR}:\$PATH\""
    ;;
esac
