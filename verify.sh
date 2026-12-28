#!/bin/bash
# The default suite uses dummy data, loopback sockets and a private test home.
# It never suspends the installed monitor or changes the system proxy.
set -euo pipefail
cd "$(dirname "$0")"
case "$#" in
    0) ;;
    1) [[ "$1" == "--live" ]] || { echo "Usage: ./verify.sh [--live]" >&2; exit 2; } ;;
    *) echo "Usage: ./verify.sh [--live]" >&2; exit 2 ;;
esac
./build.sh
(cd gateway && go vet ./... && go test -race -v -count=1 -timeout=60s ./...)
for test in NetworkChecks AuditChecks ControllerChecks; do
    bash tests/run-swift.sh "tests/$test.swift"
done
bash tests/app-status.sh
bash tests/onboarding.sh
bash tests/visual.sh
if [[ "$#" == 1 ]]; then bash tests/run-swift.sh tests/LiveCheck.swift; fi
codesign --verify --deep --strict "build/克学上网 · Claude Control.app"
echo "PASS Claude Control $(plutil -extract CFBundleShortVersionString raw -- Info.plist)"
