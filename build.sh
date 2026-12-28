#!/bin/bash
set -eu
export MACOSX_DEPLOYMENT_TARGET=14.0
cd "$(dirname "$0")"
app="$PWD/build/克学上网 · Claude Control.app/Contents"
if [[ -d "$app" ]]; then
    prior=$(mktemp -d "$PWD/build/old.XXXXXX")
    mv "$app" "$prior/Contents"
fi
mkdir -p "$app/MacOS"
cp Info.plist "$app/"
./dock/build.sh
mkdir -p "$app/Resources" build/CC.iconset
swift dock/Icon.swift "$app/Resources"
cp 使用说明.txt "$app/Resources/"
for name in Claude Orca;do
    ditto "build/dock/$name · 克学版.app" "$app/Resources/Launchers/$name · 克学版.app"
done
iconutil -c icns build/CC.iconset -o "$app/Resources/Keke.icns"
plutil -insert CFBundleIconFile -string Keke.icns "$app/Info.plist"
(cd gateway && go test ./... && go build -trimpath -o "$app/MacOS/harbor-gate" .)
swiftc -target arm64-apple-macosx14.0 -swift-version 5 -O main.swift Dashboard.swift Desktop.swift UI/*.swift Setup/*.swift Network/*.swift -o "$app/MacOS/ClaudeControl"
codesign --force -s - "$app/MacOS/harbor-gate"
codesign --force -s - "$app/.."
codesign --verify --deep --strict "$app/.."
