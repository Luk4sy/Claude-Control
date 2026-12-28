#!/bin/bash
set -eu
export MACOSX_DEPLOYMENT_TARGET=14.0
cd "$(dirname "$0")/.."
mkdir -p build/dock build/CC.iconset
swift dock/Icon.swift build/dock
swiftc -target arm64-apple-macosx14.0 -O -parse-as-library dock/Launcher.swift -o build/dock/HarborLauncher
swiftc -target arm64-apple-macosx14.0 -O dock/Badge.swift -o build/dock/Badge
for target in Claude Orca; do
  contents="build/dock/${target} · 克学版.app/Contents"
  mkdir -p "$contents/MacOS" "$contents/Resources" "build/dock/$target.iconset"
  build/dock/Badge "/Applications/$target.app" "build/dock/$target.iconset"
  iconutil -c icns "build/dock/$target.iconset" -o "$contents/Resources/Harbor.icns"
  cp build/dock/HarborLauncher "$contents/MacOS/"
  cp Info.plist "$contents/"
  plutil -replace CFBundleName -string "${target} · 克学版" "$contents/Info.plist"
  plutil -replace CFBundleExecutable -string HarborLauncher "$contents/Info.plist"
  plutil -replace CFBundleIdentifier -string "local.netharbor.launch.$target" "$contents/Info.plist"
  plutil -insert CFBundleIconFile -string Harbor.icns "$contents/Info.plist"
  plutil -insert HarborTarget -string "$target" "$contents/Info.plist"
  codesign --force -s - "$contents/.."
  codesign --verify --strict "$contents/.."
done
