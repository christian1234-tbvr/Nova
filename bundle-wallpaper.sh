#!/usr/bin/env bash
# =============================================================================
#  bundle-wallpaper.sh
#  Copies your wallpaper image next to build-iso.sh as "wallpaper.jpg"
#  Run this BEFORE build-iso.sh
#  Usage: bash bundle-wallpaper.sh /path/to/your-image.jpg
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="${SCRIPT_DIR}/wallpaper.jpg"

if [[ $# -lt 1 ]]; then
  # Auto-detect: look for the uploaded file by its known name
  CANDIDATES=(
    "${SCRIPT_DIR}/167222-angle-design-rectangle-grey-triangle-1516x3200.jpg"
    "${SCRIPT_DIR}/wallpaper-source.jpg"
  )
  FOUND=""
  for c in "${CANDIDATES[@]}"; do
    [[ -f "$c" ]] && { FOUND="$c"; break; }
  done
  [[ -z "$FOUND" ]] && {
    echo "Usage: bash bundle-wallpaper.sh /path/to/image.jpg"
    exit 1
  }
  SRC="$FOUND"
else
  SRC="$1"
fi

[[ -f "$SRC" ]] || { echo "File not found: $SRC"; exit 1; }

cp "$SRC" "$TARGET"
echo "✓  Wallpaper bundled → ${TARGET}  ($(du -sh "$TARGET" | cut -f1))"
echo "   Now run:  sudo bash build-iso.sh"
