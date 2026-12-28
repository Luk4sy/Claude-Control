#!/bin/bash
set -eu
if grep -q '127.0.0.1:17897' "$HOME/.claude/settings.json" 2>/dev/null; then echo "请先在菜单栏恢复 Claude Code 原代理"; exit 1; fi
p="$HOME/Library/LaunchAgents/local.netharbor.monitor.plist"
launchctl bootout "gui/$UID/local.netharbor.monitor" || true
backup=$(mktemp -d "$HOME/.Trash/克学上网 · Claude Control.XXXXXX")
swift "$(dirname "$0")/dock/pins.swift" --remove
for name in Claude Orca; do
    launcher="$HOME/Applications/${name} · 克学版.app"
    if [[ -d "$launcher" ]] && [[ "$(plutil -extract CFBundleIdentifier raw "$launcher/Contents/Info.plist")" == "local.netharbor.launch.$name" ]]; then
        mv "$launcher" "$backup/"
    fi
done
killall -u "$(id -un)" Dock || true
mv "$p" "$HOME/Applications/克学上网 · Claude Control.app" "$backup/"
echo "已移入废纸篓，保留了本地日志及配置。"
