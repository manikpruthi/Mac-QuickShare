#!/bin/bash
# Signing-only packaging. Run on the dedicated ephemeral GitHub macOS runner.
set -euo pipefail
umask 077
: "${MAC_SIGN_P12:?Set the encrypted signing identity in the GitHub environment}"
: "${MAC_SIGN_PASSWORD:?Set its password in the GitHub environment}"
: "${EXPECTED_DIGEST:?Missing unsigned build digest}"
: "${RUNNER_TEMP:?GitHub Actions runner directory is required}"
: "${APP_NAME:?}"
: "${BUNDLE_ID:?}"
: "${DMG_FILE:?}"
: "${INPUT_ZIP:?}"
: "${RELEASE_OUT:?}"

fingerprint=B5A7080245F1506326A1C2E6323612DA91B01575
[[ "$EXPECTED_DIGEST" =~ ^[0-9a-f]{64}$ ]]
test "$(shasum -a 256 "$INPUT_ZIP" | cut -d' ' -f1)" = "$EXPECTED_DIGEST"
work=$(mktemp -d "$RUNNER_TEMP/personal-signing.XXXXXX")
keychain="$work/signing.keychain-db"
mounted=false
cleanup() {
    if "$mounted"; then hdiutil detach "$work/mount" >/dev/null 2>&1 || true; fi
    security delete-keychain "$keychain" >/dev/null 2>&1 || true
    rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 130' HUP INT TERM

# Validate the source bundle and pinned identity before applying any signature.
mkdir -p "$work/source" "$work/staging" "$work/mount" "$RELEASE_OUT"
ditto -x -k "$INPUT_ZIP" "$work/source"
test "$(ls -A "$work/source")" = "$APP_NAME.app"
test -z "$(find "$work/source" -type l -print -quit)"
app="$work/source/$APP_NAME.app"
test -d "$app"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")" = "$BUNDLE_ID"
test "$(lipo -archs "$app/Contents/MacOS/$APP_NAME")" = arm64
codesign --verify --deep --strict "$app"

printf '%s' "$MAC_SIGN_P12" | base64 -D > "$work/identity.p12"
keychain_password=$(openssl rand -hex 32)
security create-keychain -p "$keychain_password" "$keychain"
security list-keychains -d user -s "$keychain"
security set-keychain-settings -lut 1800 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$work/identity.p12" -k "$keychain" -P "$MAC_SIGN_PASSWORD" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$keychain_password" "$keychain" >/dev/null
security find-identity -p codesigning "$keychain" | grep -F "$fingerprint"
security find-certificate -p "$keychain" | openssl x509 -outform DER | shasum -a 256 | grep '^5f1e7b06c8837493ee66437c5dcba0b5daa6290f027fa93e85825b75fdd72f95 '
rm -f "$work/identity.p12"
unset MAC_SIGN_P12 MAC_SIGN_PASSWORD keychain_password

# Both supported apps contain one Mach-O executable and no app helpers or entitlements.
# Fail if new framework/plugin/XPC/helper bundle structure ever appears.
for nested in Frameworks PlugIns XPCServices Helpers Library; do
    test ! -e "$app/Contents/$nested" || { echo "Review nested signing before packaging $nested" >&2; exit 1; }
done
test "$(find "$app/Contents/MacOS" -type f | wc -l | tr -d ' ')" = 1
requirement="identifier \"$BUNDLE_ID\" and certificate leaf = H\"$fingerprint\""
sign=(codesign --force --timestamp=none --keychain "$keychain" --sign "$fingerprint")
"${sign[@]}" --preserve-metadata=entitlements,flags -r "=designated => $requirement" "$app"
verify() {
    codesign --verify --deep --strict -R "=$requirement" "$1"
    test "$(lipo -archs "$1/Contents/MacOS/$APP_NAME")" = arm64
}
verify "$app"
ditto "$app" "$work/staging/$APP_NAME.app"
ln -s /Applications "$work/staging/Applications"
if [[ "${DMG_PACKAGER:-hdiutil}" == diskutil ]]; then
    diskutil image create from --format UDZO --volumeName "$APP_NAME" "$work/staging" "$RELEASE_OUT/$DMG_FILE" >/dev/null
else
    hdiutil create -volname "$APP_NAME" -srcfolder "$work/staging" -format UDZO "$RELEASE_OUT/$DMG_FILE" >/dev/null
fi
"${sign[@]}" "$RELEASE_OUT/$DMG_FILE"
codesign --verify --strict -R "=certificate leaf = H\"$fingerprint\"" "$RELEASE_OUT/$DMG_FILE"
hdiutil verify "$RELEASE_OUT/$DMG_FILE"
hdiutil attach -nobrowse -readonly -mountpoint "$work/mount" "$RELEASE_OUT/$DMG_FILE" >/dev/null
mounted=true
verify "$work/mount/$APP_NAME.app"
hdiutil detach "$work/mount" >/dev/null
mounted=false

if [[ -n "${ZIP_FILE:-}" ]]; then
    ditto -c -k --norsrc --noextattr --keepParent "$work/staging/$APP_NAME.app" "$RELEASE_OUT/$ZIP_FILE"
    mkdir "$work/verify-zip"
    ditto -x -k "$RELEASE_OUT/$ZIP_FILE" "$work/verify-zip"
    verify "$work/verify-zip/$APP_NAME.app"
fi

(
    cd "$RELEASE_OUT"
    if [[ -n "${ZIP_FILE:-}" ]]; then
        shasum -a 256 "$DMG_FILE" "$ZIP_FILE" > SHA256SUMS.txt
    else
        shasum -a 256 "$DMG_FILE" > SHA256SUMS.txt
    fi
    shasum -a 256 -c SHA256SUMS.txt
)
