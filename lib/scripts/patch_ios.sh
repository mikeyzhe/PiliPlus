#!/bin/bash
# Bash port of lib/scripts/patch.ps1 for the iOS platform (personal build).
#
# Applies, in order:
#   1. workspace patches (bottom_sheet_ios_piliplus, geetest_ios)
#   2. Flutter framework patches inside $FLUTTER_ROOT
#   3. material_ui patches inside the pub cache (refreshed pristine first)
#   4. cupertino_ui patch inside the pub cache
#
# Requires: git, flutter on PATH or FLUTTER_ROOT set, bash port of patch.ps1
# semantics (CRLF normalization for material/cupertino patches is done on
# temp copies; the repo's patch files are never modified in place).
#
# Usage:
#   FLUTTER_ROOT=~/SDKs/flutter bash lib/scripts/patch_ios.sh
#   # run from anywhere; the repo root is derived from this script's location.
set -e

WS="$(cd "$(dirname "$0")/../.." && pwd)"
FLUTTER_ROOT="${FLUTTER_ROOT:-$HOME/SDKs/flutter}"
PUBCACHE="$HOME/.pub-cache/hosted/pub.dev"
export PATH="$FLUTTER_ROOT/bin:$PATH"

echo "== [1/5] workspace patches (ios)"
cd "$WS"
git apply lib/scripts/bottom_sheet_ios_piliplus.patch
echo "bottom_sheet_ios_piliplus applied"
git apply lib/scripts/geetest_ios.patch
echo "geetest_ios applied"

echo "== [2/5] flutter framework patches"
cd "$FLUTTER_ROOT"
FW_PATCHES=(
  modal_barrier text_selection mouse_cursor image_anim layout_builder
  navigation_drawer popup_menu fab null_safety_for_selectable_region
  selectable_region editable_text text_field scroll_position scrollable
  scrollable_gesture draggable_scrollable_sheet scaffold text text_painter
  sliver refresh_indicator double_tap_gesture media_query
  # ios additions
  scroll_view bottom_sheet_ios_flutter navigator
)
for p in "${FW_PATCHES[@]}"; do
  git apply "$WS/lib/scripts/$p.patch"
  echo "$p applied"
done

echo "== [3/5] refresh material_ui in pub cache"
cd "$WS"
rm -rf "$PUBCACHE"/material_ui-*
flutter pub get >/dev/null
MU_DIR=$(ls -d "$PUBCACHE"/material_ui-* | tail -n 1)
echo "material_ui dir: $MU_DIR"
# CI (patch.ps1) CRLF-normalizes the material patches in place; use a temp
# dir instead so the repo stays clean.
MAT_TMP="$(mktemp -d)"
for f in "$WS"/lib/scripts/material/*.patch; do
  tr -d '\r' < "$f" > "$MAT_TMP/$(basename "$f")"
done

echo "== [4/5] material_ui patches"
cd "$MU_DIR"
MAT_PATCHES=(
  material/modal_barrier_material material/navigation_drawer
  material/popup_menu material/fab material/text_field material/scaffold
  material/refresh_indicator material/tabs
  material/bottom_sheet_ios_flutter_material
)
for p in "${MAT_PATCHES[@]}"; do
  git apply "$MAT_TMP/$(basename "$p" 2>/dev/null || echo "$p").patch" \
    || git apply "$WS/lib/scripts/$p.patch"
  echo "$p applied"
done

echo "== [5/5] cupertino_ui patch"
CU_TMP="$(mktemp -d)"
for f in "$WS"/lib/scripts/cupertino/*.patch; do
  tr -d '\r' < "$f" > "$CU_TMP/$(basename "$f")"
done
CU_DIR=$(ls -d "$PUBCACHE"/cupertino_ui-* | tail -n 1)
echo "cupertino_ui dir: $CU_DIR"
cd "$CU_DIR"
git apply "$CU_TMP/bottom_sheet_ios_flutter.patch"
echo "cupertino/bottom_sheet_ios_flutter applied"

echo "ALL PATCHES APPLIED"
