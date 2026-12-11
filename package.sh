#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)"
APP_NAME="Mac-QuickShare"
ARCH="${MAC_QUICKSHARE_ARCH:-arm64}"
BUILD_DIR="${MAC_QUICKSHARE_BUILD_DIR:-$HOME/Library/Caches/MacQuickShareBuild}"
RELEASE_DIR="${MAC_QUICKSHARE_RELEASE_DIR:-release}"
APP="$BUILD_DIR/$APP_NAME.app"

MAC_QUICKSHARE_ARCH="$ARCH" MAC_QUICKSHARE_BUILD_DIR="$BUILD_DIR" ./build.sh release

ACTUAL_ARCHS="$(lipo -archs "$APP/Contents/MacOS/$APP_NAME")"
if [ "$ACTUAL_ARCHS" != "$ARCH" ]; then
    echo "Expected architecture '$ARCH', got '$ACTUAL_ARCHS'" >&2
    exit 1
fi
codesign --verify --deep --strict "$APP"

rm -rf "$RELEASE_DIR"
mkdir -p "$RELEASE_DIR"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/$APP_NAME.app"
ditto -c -k --norsrc --noextattr --keepParent "$STAGE/$APP_NAME.app" \
    "$RELEASE_DIR/Mac-QuickShare-$VERSION.zip"

ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -ov -format UDZO \
    "$RELEASE_DIR/Mac-QuickShare-$VERSION.dmg" >/dev/null
rm -rf "$STAGE"
trap - EXIT
touch "$RELEASE_DIR/.metadata_never_index"

(
    cd "$RELEASE_DIR"
    shasum -a 256 "Mac-QuickShare-$VERSION.dmg" "Mac-QuickShare-$VERSION.zip" > SHA256SUMS.txt
)

echo "Packaged:"
ls -lh "$RELEASE_DIR"
