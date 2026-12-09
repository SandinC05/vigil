#!/usr/bin/env bash
#
# release.sh — cut a new Vigil release end-to-end.
#
# Usage:
#   scripts/release.sh <version> [--notes "..."]
#
# Example:
#   scripts/release.sh 1.0.1 --notes "Logo, CPU optimizations, settings toggles, question timeout."
#
# What it does:
#   1. Bumps CFBundleShortVersionString + CFBundleVersion in project.yml
#   2. Runs xcodegen so the change picks up in Xcode
#   3. Builds Vigil.app (Release, ad-hoc signed)
#   4. Stages + creates Vigil-<version>.dmg via hdiutil
#   5. Signs the DMG with Sparkle's `sign_update` (EdDSA private key
#      lives in macOS Keychain — generated once with generate_keys)
#   6. Updates web/appcast.xml with a new <item> for this release
#   7. rsyncs the DMG and the appcast to the VPS
#   8. Curls the appcast back to confirm Sparkle clients will see
#      the new version
#
# Prerequisites (one-time):
#   * vendor/bin/sign_update available (ships with the Sparkle tarball)
#   * SSH access to the site host, given by env vars (never committed):
#       VIGIL_RSYNC_DEST=user@host:/path/to/site   VIGIL_SSH_PORT=22 (optional)
#   * Apple Music style cleanliness in your working tree (no
#     uncommitted version bumps — this script writes the bump itself)

set -euo pipefail

: "${VIGIL_RSYNC_DEST:?define VIGIL_RSYNC_DEST=user@host:/path/to/site (see docs/build-y-release.md)}"
VIGIL_SSH_PORT="${VIGIL_SSH_PORT:-22}"

# ── args ─────────────────────────────────────────────────────────
VERSION="${1:-}"
shift || true

if [ -z "$VERSION" ]; then
    echo "✖︎ usage: $0 <version> [--notes \"...\"]"
    echo "         e.g. $0 1.0.1 --notes \"Bug fixes and CPU optimizations.\""
    exit 1
fi

NOTES=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        --notes)
            shift
            NOTES="${1:-}"
            ;;
        *)
            echo "✖︎ unknown arg: $1"
            exit 1
            ;;
    esac
    shift || true
done

# Semver gut-check: X.Y.Z with optional pre-release suffix. Sparkle's
# numeric comparison reads "1.0.10" > "1.0.9" correctly, so plain
# integers are fine; we just want to catch typos like "v1.0.1".
if ! [[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)+([.\-][0-9A-Za-z]+)*$ ]]; then
    echo "✖︎ version must look like X.Y.Z (got: $VERSION)"
    exit 1
fi

# ── paths ────────────────────────────────────────────────────────
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT/build"
STAGING="$BUILD_DIR/staging"
DERIVED="$BUILD_DIR/DerivedData"
WEB_DIR="$ROOT/web"
APPCAST="$WEB_DIR/appcast.xml"
SIGN_UPDATE="$ROOT/vendor/bin/sign_update"

DMG_NAME="Vigil-$VERSION"
DMG_PATH="$BUILD_DIR/$DMG_NAME.dmg"
DOWNLOAD_URL="https://vigil-notch.app/releases/$DMG_NAME.dmg"

cd "$ROOT"

echo "▶︎ Vigil $VERSION — release"
echo "  download URL: $DOWNLOAD_URL"
[ -n "$NOTES" ] && echo "  notes:        $NOTES"
echo

# ── sanity ───────────────────────────────────────────────────────
if [ ! -x "$SIGN_UPDATE" ]; then
    echo "✖︎ $SIGN_UPDATE not found — download the Sparkle tarball into vendor/."
    exit 1
fi

# Build numbers stay numeric. Sparkle ranks by CFBundleVersion when
# CFBundleShortVersionString matches, so we bump both together.
BUILD_NUM=$(date +%Y%m%d%H%M)

# ── bump project.yml ─────────────────────────────────────────────
echo "▶︎ bump project.yml → $VERSION (build $BUILD_NUM)"
python3 - "$VERSION" "$BUILD_NUM" "$ROOT/project.yml" <<'PY'
import sys, re, pathlib

version, build, path = sys.argv[1], sys.argv[2], sys.argv[3]
p = pathlib.Path(path)
text = p.read_text()
# CFBundleShortVersionString + CFBundleVersion live in the info: block
text = re.sub(r'CFBundleShortVersionString:\s*"[^"]*"',
              f'CFBundleShortVersionString: "{version}"', text)
text = re.sub(r'CFBundleVersion:\s*"[^"]*"',
              f'CFBundleVersion: "{build}"', text)
# MARKETING_VERSION + CURRENT_PROJECT_VERSION mirror them in settings:
text = re.sub(r'MARKETING_VERSION:\s*"[^"]*"',
              f'MARKETING_VERSION: "{version}"', text)
text = re.sub(r'CURRENT_PROJECT_VERSION:\s*"[^"]*"',
              f'CURRENT_PROJECT_VERSION: "{build}"', text)
p.write_text(text)
print(f"  project.yml: short={version}, build={build}")
PY

# ── regenerate Xcode project ─────────────────────────────────────
echo "▶︎ xcodegen"
xcodegen generate >/dev/null

# ── build Release ───────────────────────────────────────────────
echo "▶︎ xcodebuild (Release, ad-hoc)"
rm -rf "$STAGING" "$DMG_PATH"
mkdir -p "$BUILD_DIR" "$STAGING"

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

# ── deep re-sign ─────────────────────────────────────────────────
# Sparkle ships its inner XPC services + Updater.app pre-signed with
# their own identity. xcodebuild signs the outer bundle but doesn't
# re-sign Sparkle's inner pieces, so the running binary and the
# Sparkle framework end up with mismatched signing chains. macOS
# refuses to load the framework with: "mapping process and mapped
# file (non-platform) have different Team IDs". The fix is to deep-
# resign every embedded executable + framework with the same ad-hoc
# identity the main binary uses. `--preserve-metadata=entitlements`
# keeps Sparkle's XPC entitlements intact.
echo "▶︎ deep re-sign (ad-hoc)"
/usr/bin/codesign --force --deep --sign - \
    --preserve-metadata=entitlements "$APP_PATH" 2>&1 | tail -5

# ── stage ────────────────────────────────────────────────────────
echo "▶︎ staging + dmg"
cp -R "$APP_PATH" "$STAGING/Vigil.app"
ln -s /Applications "$STAGING/Applications"

hdiutil create \
    -volname "Vigil $VERSION" \
    -srcfolder "$STAGING" \
    -ov \
    -format UDZO \
    "$DMG_PATH" > /dev/null
rm -rf "$STAGING"

DMG_SIZE=$(stat -f %z "$DMG_PATH")
DMG_HUMAN=$(du -h "$DMG_PATH" | awk '{print $1}')
echo "  $DMG_PATH ($DMG_HUMAN, $DMG_SIZE bytes)"

# ── sign with Sparkle EdDSA ──────────────────────────────────────
echo "▶︎ sign_update"
SIGN_OUTPUT=$("$SIGN_UPDATE" "$DMG_PATH")
# sign_update prints `sparkle:edSignature="..." length="..."`. We need
# both fields verbatim for the appcast.
ED_SIG=$(echo "$SIGN_OUTPUT" | sed -nE 's/.*sparkle:edSignature="([^"]+)".*/\1/p')
ED_LEN=$(echo "$SIGN_OUTPUT" | sed -nE 's/.*length="([^"]+)".*/\1/p')
if [ -z "$ED_SIG" ] || [ -z "$ED_LEN" ]; then
    echo "✖︎ sign_update output unparseable:"
    echo "$SIGN_OUTPUT"
    exit 1
fi
echo "  edSignature: $(echo "$ED_SIG" | cut -c1-32)…"
echo "  length:      $ED_LEN"

# ── update appcast.xml ───────────────────────────────────────────
echo "▶︎ appcast.xml"
PUBDATE=$(LC_ALL=C date "+%a, %d %b %Y %H:%M:%S %z")

# Insert a new <item> before the closing </channel>. New items go to
# the top so Sparkle's "pick latest by version" still works either
# way but the file reads chronologically.
python3 - "$APPCAST" "$VERSION" "$BUILD_NUM" "$DOWNLOAD_URL" "$ED_SIG" "$ED_LEN" "$PUBDATE" "$NOTES" <<'PY'
import sys, pathlib, re, html

appcast, version, build, url, sig, length, pub, notes = sys.argv[1:]
p = pathlib.Path(appcast)
text = p.read_text()
notes_html = html.escape(notes) if notes else f"Vigil {version}"
item = f"""        <item>
            <title>Vigil {version}</title>
            <description><![CDATA[{notes_html}]]></description>
            <pubDate>{pub}</pubDate>
            <sparkle:version>{build}</sparkle:version>
            <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>13.0</sparkle:minimumSystemVersion>
            <enclosure
                url="{url}"
                length="{length}"
                type="application/octet-stream"
                sparkle:edSignature="{sig}" />
        </item>
"""
# Drop any prior item for the same version so re-running release.sh
# replaces it instead of stacking duplicates.
pattern = re.compile(
    r"\s*<item>.*?<sparkle:shortVersionString>" +
    re.escape(version) +
    r"</sparkle:shortVersionString>.*?</item>",
    re.DOTALL,
)
text = pattern.sub("", text)
text = text.replace("    </channel>", item + "    </channel>")
p.write_text(text)
print(f"  appended <item> for {version} (build {build})")
PY

# ── rsync to VPS ─────────────────────────────────────────────────
echo "▶︎ rsync to vigil-notch.app"
rsync -avz --progress -e "ssh -p $VIGIL_SSH_PORT" "$DMG_PATH" \
    "$VIGIL_RSYNC_DEST/releases/" 2>&1 \
    | grep -vE '^(sending|sent|total|building|$)' || true
rsync -avz -e "ssh -p $VIGIL_SSH_PORT" "$APPCAST" \
    "$VIGIL_RSYNC_DEST/appcast.xml" 2>&1 \
    | grep -vE '^(sending|sent|total|building|$)' || true

# ── verify ───────────────────────────────────────────────────────
echo "▶︎ verify"
DMG_STATUS=$(curl -sI -o /dev/null -w "%{http_code}" "$DOWNLOAD_URL")
echo "  $DOWNLOAD_URL → HTTP $DMG_STATUS"
APPCAST_VERSION=$(curl -s https://vigil-notch.app/appcast.xml \
    | grep -E '<sparkle:shortVersionString>' \
    | head -1 \
    | sed -E 's|.*<sparkle:shortVersionString>([^<]+)</sparkle:shortVersionString>.*|\1|')
echo "  appcast top item: $APPCAST_VERSION"

if [ "$DMG_STATUS" = "200" ] && [ "$APPCAST_VERSION" = "$VERSION" ]; then
    echo
    echo "✓ Vigil $VERSION live."
    echo "  Sparkle clients will see it within the next scheduled poll"
    echo "  (1h) or when the user clicks 'Check for Updates'."
else
    echo
    echo "✖︎ verification failed — check the VPS manually."
    exit 1
fi
