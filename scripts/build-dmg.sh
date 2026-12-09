#!/usr/bin/env bash
#
# build-dmg.sh — produce a distributable Vigil.dmg from a Release
# build of the app.
#
# Output:
#   build/Vigil-<version>.dmg
#
# Steps:
#   1. xcodegen generate (fresh Xcode project)
#   2. xcodebuild in Release config, ad-hoc signed
#   3. Copy Vigil.app into a staging folder
#   4. hdiutil creates a compressed DMG with the .app and an
#      /Applications symlink (the classic drag-to-install layout)
#
# Notes:
# - Ad-hoc signing (`CODE_SIGN_IDENTITY="-"`) is kept — with our
#   memory note that `CODE_SIGNING_ALLOWED=NO` breaks MediaRemote
#   and other system APIs. We intentionally do NOT notarize here;
#   that's a post-Developer-ID step for v1.0 public.
# - Release config strips unnecessary debug info automatically, so
#   the resulting app is noticeably smaller + cooler at idle than
#   the Debug build you've been running out of DerivedData.

set -euo pipefail

# ── paths ────────────────────────────────────────────────────────
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT/build"
STAGING="$BUILD_DIR/staging"
DERIVED="$BUILD_DIR/DerivedData"

cd "$ROOT"

# Pick up version from project.yml's CFBundleShortVersionString.
VERSION=$(awk '/CFBundleShortVersionString/ { gsub(/"/, "", $2); print $2; exit }' project.yml)
[ -z "$VERSION" ] && VERSION="0.0.0"

DMG_NAME="Vigil-$VERSION"
DMG_PATH="$BUILD_DIR/$DMG_NAME.dmg"

echo "▶︎ Vigil $VERSION — Release DMG build"
echo "  root:     $ROOT"
echo "  output:   $DMG_PATH"
echo

# ── clean ────────────────────────────────────────────────────────
rm -rf "$STAGING" "$DMG_PATH"
mkdir -p "$BUILD_DIR" "$STAGING"

# ── regenerate project ──────────────────────────────────────────
echo "▶︎ xcodegen"
xcodegen generate

# ── build Release ───────────────────────────────────────────────
echo "▶︎ xcodebuild (Release, ad-hoc)"
xcodebuild \
    -project Vigil.xcodeproj \
    -scheme Vigil \
    -configuration Release \
    -derivedDataPath "$DERIVED" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM="" \
    build 2>&1 | grep -E "(error:|warning:|BUILD SUCCEEDED|BUILD FAILED|\\*\\*)" || true

APP_PATH="$DERIVED/Build/Products/Release/Vigil.app"
if [ ! -d "$APP_PATH" ]; then
    echo "✖︎ Release build not found at $APP_PATH"
    exit 1
fi

# ── stage ────────────────────────────────────────────────────────
echo "▶︎ staging"
cp -R "$APP_PATH" "$STAGING/Vigil.app"
ln -s /Applications "$STAGING/Applications"

# ── dmg ──────────────────────────────────────────────────────────
echo "▶︎ hdiutil create"
hdiutil create \
    -volname "Vigil $VERSION" \
    -srcfolder "$STAGING" \
    -ov \
    -format UDZO \
    "$DMG_PATH" > /dev/null

# ── cleanup staging ─────────────────────────────────────────────
rm -rf "$STAGING"

# ── summary ──────────────────────────────────────────────────────
SIZE=$(du -h "$DMG_PATH" | awk '{print $1}')
echo
echo "✓ $DMG_PATH ($SIZE)"
echo
echo "Install:"
echo "  1. Double-click the DMG"
echo "  2. Drag Vigil.app to Applications"
echo "  3. First launch: macOS will ask to allow — System Settings →"
echo "     Privacy & Security → 'Open Anyway' (one-time, 30s)"
