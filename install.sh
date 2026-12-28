#!/bin/bash
set -eu
cd "$(dirname "$0")"
umask 077
d="$HOME/Library/Application Support/NetHarbor"
a="$HOME/Applications/克学上网 · Claude Control.app"
p="$HOME/Library/LaunchAgents/local.netharbor.monitor.plist"
mkdir -p "$d" "$HOME/Applications" "$HOME/Library/LaunchAgents"
test ! -e "$a" && test ! -e "$p" || { echo "Already installed"; exit 1; }
test -f "$d/approved-ip" || printf "%s" "${1:?supply confirmed IPv4}" > "$d/approved-ip"
cp 使用说明.txt "$d/"
ditto "build/克学上网 · Claude Control.app" "$a"
codesign --verify --deep --strict "$a"
cat > "$p" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Label</key><string>local.netharbor.monitor</string>
<key>ProgramArguments</key><array><string>$a/Contents/MacOS/ClaudeControl</string><string>--background</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
<key>LimitLoadToSessionType</key><string>Aqua</string>
<key>ProcessType</key><string>Interactive</string>
</dict></plist>
PLIST
plutil -lint "$p"
launchctl bootstrap "gui/$UID" "$p"
