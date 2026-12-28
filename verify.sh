#!/bin/bash
set -eu
pid=$(launchctl print "gui/$UID/local.netharbor.monitor" | awk '/^[[:space:]]*pid = /{print $3;exit}')
test "$(ps -p "$pid" -o comm=)" = "$HOME/Applications/克学上网 · Claude Control.app/Contents/MacOS/ClaudeControl"
probe(){ curl -q --noproxy '' -sS --max-time 5 --proxy http://127.0.0.1:17897 https://api.ipify.org -w ' CONNECT=%{http_connect}\n'; }
probe
trap 'kill -CONT "$pid" 2>/dev/null || true' EXIT
kill -STOP "$pid"
sleep 13
result=$(probe 2>&1 || true)
echo "$result"
[[ "$result" = *CONNECT=503* ]]
kill -CONT "$pid";trap - EXIT
sleep 6
probe
