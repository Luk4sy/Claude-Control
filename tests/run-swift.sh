#!/bin/bash
# Run a Swift harness with a private home. Do not bind the installed gateway.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/claude-control-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
sed -e '/^let dockName=/,$d' \
    -e 's|^let home = fm.homeDirectoryForCurrentUser$|let home = URL(fileURLWithPath:CommandLine.arguments[1])|' \
    main.swift > "$work/main.swift"
grep -q '^let home = URL(fileURLWithPath:CommandLine.arguments' "$work/main.swift"
cat >> "$work/main.swift" <<'SWIFT'
let showName = Notification.Name("test.show"), dockName = Notification.Name("test.dock")
let dockTarget: Desktop? = nil
SWIFT
cat "$1" >> "$work/main.swift"
if [[ "$1" == tests/DashboardPreview.swift ]]; then
    cp "build/克学上网 · Claude Control.app/Contents/Resources/"{happy,inspect,sleep,alert}.png "$work/"
fi
shopt -s nullglob
swiftc -target arm64-apple-macosx14.0 -swift-version 5 "$work/main.swift" Desktop.swift Dashboard.swift Network/*.swift UI/*.swift Setup/*.swift -o "$work/check"
"$work/check" "$work/home"
