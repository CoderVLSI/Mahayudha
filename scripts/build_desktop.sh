#!/usr/bin/env bash
set -euo pipefail

# Build Mahayudha Linux Desktop executable using Godot 4.3 headless export.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PROJECT_DIR="${REPO_ROOT}/godot"
OUT_DIR="${REPO_ROOT}/dist/linux"
OUT_BIN="${OUT_DIR}/Mahayudha.x86_64"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates/4.3.stable"

GODOT_BIN="$(command -v godot4 || command -v godot || echo "${HOME}/.local/bin/godot4")"
if [ ! -x "$GODOT_BIN" ]; then
  echo "ERROR: Godot 4 not found. Run ./scripts/setup_tools.sh first." >&2
  exit 1
fi

if [ ! -f "${TEMPLATE_DIR}/linux_release.x86_64" ]; then
  echo "ERROR: Godot 4.3 Linux export template missing at ${TEMPLATE_DIR}/linux_release.x86_64" >&2
  echo "Run: ./scripts/setup_tools.sh --with-templates" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"

echo "==> Importing/validating Godot project..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --quit

echo "==> Exporting Linux Desktop release build to ${OUT_BIN}..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Linux Desktop" "$OUT_BIN"

echo "==> Done: ${OUT_BIN}"
ls -lh "$OUT_BIN" "${OUT_DIR}/Mahayudha.pck" 2>/dev/null || ls -lh "$OUT_DIR"
