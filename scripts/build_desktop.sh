#!/usr/bin/env bash
set -euo pipefail

# Builds Mahayudha for computers with the Godot 4.3 headless export.
# Usage: build_desktop.sh [linux|windows|all]   (default: all)
# The icon inside Mahayudha.exe needs rcedit, and on Linux wine as well, both
# named in Godot's editor settings (export/windows/rcedit, export/windows/wine).

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATES="${HOME}/.local/share/godot/export_templates/4.3.stable"
GODOT_BIN="$(command -v godot4 || command -v godot || echo "${HOME}/.local/bin/godot4")"
WHAT="${1:-all}"

build() {  # preset, template, folder, program
  if [ ! -f "${TEMPLATES}/$2" ]; then
    echo "ERROR: export template $2 is missing. Run: ./scripts/setup_tools.sh --with-templates" >&2
    exit 1
  fi
  mkdir -p "${REPO_ROOT}/dist/$3"
  echo "==> Exporting $1..."
  "$GODOT_BIN" --headless --path "${REPO_ROOT}/godot" --export-release "$1" "${REPO_ROOT}/dist/$3/$4"
  ls -lh "${REPO_ROOT}/dist/$3"
}

case "$WHAT" in linux|windows|all) ;; *) echo "Usage: $0 [linux|windows|all]" >&2; exit 1 ;; esac
[ "$WHAT" = windows ] || build "Linux Desktop" linux_release.x86_64 linux Mahayudha.x86_64
[ "$WHAT" = linux ] || build "Windows Desktop" windows_release_x86_64.exe windows Mahayudha.exe
