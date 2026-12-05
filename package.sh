#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)"
APP_NAME="Mac-QuickShare"
BUILD_DIR="${MAC_QUICKSHARE_BUILD_DIR:-$HOME/Library/Caches/MacQuickShareBuild}"
RELEASE_DIR="release"
APP="$BUILD_DIR/$APP_NAME.app"

./build.sh release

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

echo "Packaged:"
ls -lh "$RELEASE_DIR"
