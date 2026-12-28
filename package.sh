#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
n="克学上网 · Claude Control.app"
stage=$(mktemp -d "$PWD/build/dmg.XXXXXX")
ditto --norsrc "build/$n" "$stage/$n"
codesign --verify --deep --strict "$stage/$n"
for f in "$stage/$n/Contents/MacOS/"* "$stage/$n/Contents/Resources/Launchers/"*"/Contents/MacOS/HarborLauncher"; do
  echo "$f"
  otool -l "$f" | awk '/minos/ {print; seen=1; if ($2+0>14) exit 1} END{if(!seen)exit 1}'
done
if LC_ALL=C grep -aRlF "$HOME/" "$stage/$n";then echo "Local paths detected";exit 1;fi
approved_ip="$HOME/Library/Application Support/NetHarbor/approved-ip"
if test -s "$approved_ip" && LC_ALL=C grep -aRlF "$(cat "$approved_ip")" "$stage/$n";then echo "Local IP detected";exit 1;fi
cp 使用说明.txt "$stage/安装与使用.txt"
cp LICENSE "$stage/LICENSE.txt"
ln -s /Applications "$stage/Applications"
mkdir -p dist
out="$PWD/dist/Claude-Control-1.7-arm64.dmg"
hdiutil create -ov -volname '克学上网 1.7' -srcfolder "$stage" -format UDZO -fs HFS+ "$out"
hdiutil verify "$out" | tail -1
shasum -a 256 "$out"
