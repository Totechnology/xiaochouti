#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="小抽屉.app"
work="$(mktemp -d "$PWD/.build.XXXXXX")"
trap 'rm -rf "$work"' EXIT
bundle="$work/$app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp Resources/Info.plist "$bundle/Contents/"
cp Resources/AppIcon.icns "$bundle/Contents/Resources/"
archs=(arm64 x86_64)
if [[ "${1:-}" == "--local" ]]; then archs=("$(uname -m)"); fi
for arch in "${archs[@]}"; do
    echo "编译 $arch"
    xcrun swiftc -swift-version 5 -target "${arch}-apple-macosx13.0" -O -whole-module-optimization Sources/*.swift -o "$work/$arch"
done
if [[ ${#archs[@]} == 1 ]]; then
    cp "$work/${archs[0]}" "$bundle/Contents/MacOS/Drawer"
else
    xcrun lipo -create "$work/arm64" "$work/x86_64" -output "$bundle/Contents/MacOS/Drawer"
fi
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict --verbose "$bundle"
ditto "$bundle" "$app"
if [[ "${1:-}" != "--local" ]]; then
    ditto -c -k --keepParent "$app" "$work/小抽屉.zip"
    mv "$work/小抽屉.zip" .
fi
echo "已生成 $PWD/$app"
