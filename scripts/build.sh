#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
swift build -c release
APP="$PWD/dist/Universal OnOff.app"
if pgrep -x UniversalOnOff >/dev/null; then
    print -u2 "Quit Universal On/Off before replacing the app. The running version and its signature must match."
    exit 1
fi
STAGING=$(mktemp -d "$PWD/.build/app-bundle.XXXXXX")
trap 'rm -rf "$STAGING"' EXIT
BUNDLE="$STAGING/Universal OnOff.app"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources" "$PWD/dist"
cp .build/release/UniversalOnOff "$BUNDLE/Contents/MacOS/UniversalOnOff"
cp Resources/Info.plist "$BUNDLE/Contents/Info.plist"
codesign --force --sign "${SIGNING_IDENTITY:--}" --identifier com.local.universal-onoff "$BUNDLE"
codesign --verify --strict "$BUNDLE"
if [[ -d "$APP" ]]; then
    mv "$APP" "$STAGING/previous.app"
fi
if ! mv "$BUNDLE" "$APP"; then
    [[ ! -d "$STAGING/previous.app" ]] || mv "$STAGING/previous.app" "$APP"
    exit 1
fi
print "Built: $APP"
