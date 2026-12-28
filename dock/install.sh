#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
d="$HOME/Library/Application Support/NetHarbor"
umask 077
defaults export com.apple.dock "$d/dock-$(date +%Y%m%d-%H%M%S).plist"
for name in Claude Orca;do
    app="${name} · 克学版.app"
    test ! -e "$HOME/Applications/$app"
    ditto "build/dock/$app" "$HOME/Applications/$app"
    codesign --verify --strict "$HOME/Applications/$app"
done
swift dock/pins.swift
killall -u "$(id -un)" Dock || true
