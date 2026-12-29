#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
for source in Catalog LayoutStore; do
  xcrun swiftc -swift-version 5 -warnings-as-errors "Sources/$source.swift" "Tests/${source}Tests.swift" -o "$work/$source"
  "$work/$source"
done
xcrun swiftc -swift-version 5 -warnings-as-errors Sources/PetQuotes.swift Tests/PetTests.swift -o "$work/Pet"
"$work/Pet"
xcrun swiftc -swift-version 5 -warnings-as-errors Sources/SmartOrganizer.swift Tests/SmartOrganizerTests.swift -o "$work/SmartOrganizer"
"$work/SmartOrganizer"
bundle="$work/DrawerTests.app/Contents"
mkdir -p "$bundle/MacOS"
cp Resources/Info.plist "$bundle/Info.plist"
/usr/bin/plutil -replace CFBundleIdentifier -string com.xiaochouti.LauncherTests "$bundle/Info.plist"
files=()
for source in Sources/*.swift; do
    if [[ "$source" != "Sources/main.swift" ]]; then files+=("$source"); fi
done
xcrun swiftc -swift-version 5 -warnings-as-errors -target "$(uname -m)-apple-macosx13.0" "${files[@]}" Tests/LauncherTests.swift -o "$bundle/MacOS/Drawer"
"$bundle/MacOS/Drawer"
