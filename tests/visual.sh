#!/bin/bash
# Render deterministic sample data. Do not contact IP services or the user's gateway.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/visual
bash tests/run-swift.sh tests/DashboardPreview.swift
for name in ready ready-dark alert blocked details menu; do
    sips -Z 900 "build/visual/$name.png" --out "build/visual/$name-small.png" >/dev/null
done
