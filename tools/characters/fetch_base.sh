#!/usr/bin/env bash
# Downloads the CC0 MakeHuman base-body data used by build_heroes.py (about 200 MB, not committed).
set -euo pipefail
DEST="${1:-$(cd "$(dirname "$0")" && pwd)/.base}"
mkdir -p "$DEST"
curl -fsSL https://registry.npmjs.org/ara3d-data/-/ara3d-data-1.4.0.tgz | tar xz -C "$DEST"
echo "Base data ready: $DEST/package/assets"
