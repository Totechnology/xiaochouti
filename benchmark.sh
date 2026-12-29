#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d)"
bundle="$work/PagingBenchmark.app/Contents"
trap 'find "$work" -depth -delete' EXIT
mkdir -p "$bundle/MacOS"
cp Resources/Info.plist "$bundle/Info.plist"
/usr/bin/plutil -replace CFBundleIdentifier -string "com.xiaochouti.PagingBenchmark.$(uuidgen)" "$bundle/Info.plist"
files=()
for source in "${1:-Sources}"/*.swift; do
    if [[ "${source##*/}" != main.swift ]]; then files+=("$source"); fi
done
xcrun swiftc -swift-version 5 -O -whole-module-optimization -target "$(uname -m)-apple-macosx13.0" \
    "${files[@]}" Tests/PagingBenchmark.swift -o "$bundle/MacOS/Drawer"
"$bundle/MacOS/Drawer"
