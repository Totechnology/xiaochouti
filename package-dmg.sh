#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="小抽屉.app"
version=$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")
name="小抽屉-$version"
work=$(mktemp -d)
stage="$work/source"
mount="$work/mounted"
mkdir "$stage" "$mount"
cleanup() {
  if [[ -d "$mount/$app" ]]; then hdiutil detach "$mount" || return; fi
  rm -rf "$work"
}
trap cleanup EXIT
ditto --noextattr --norsrc "$app" "$stage/$app"
ln -s /Applications "$stage/Applications"
cat > "$stage/安装与使用.txt" <<TXT
小抽屉 $version  ·  收拾一下
适用于 macOS 13 及以上版本的 Apple 芯片和 Intel Mac

安装
将“小抽屉”拖到同一窗口里的 Applications（应用程序）文件夹。
复制完成后推出磁盘映像，从“应用程序”中打开小抽屉。

这个试用版采用本地临时签名，未经 Apple 公证。首次打开时，系统可能提示无法验证开发者。请先向分享者确认文件来源。无需关闭系统安全功能。

使用
按 Control + Option + 空格唤出或收起。快捷键仅在小抽屉运行时生效。
直接输入应用名称或拼音，按回车打开。
在空白处左右拖动翻页。拖动图标可调整顺序，拖到另一图标上可创建文件夹。
点左上角“智能整理”（Command + G）自动分类，Command + Z 撤销。
搜索结果按 Option + 回车定位原位置；右键文件夹可换个性封面或解散。
点右上角齿轮可更换快捷键、配色与布局备份。按 Esc 收起，Command + Q 退出。
TXT
hdiutil create -quiet -volname "小抽屉 $version" -srcfolder "$stage" -fs HFS+ -format UDZO "$work/$name.dmg"
hdiutil verify -quiet "$work/$name.dmg"
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" "$work/$name.dmg"
ls -la "$mount"
test "$(readlink "$mount/Applications")" = /Applications
ditto "$mount/$app" "$work/$app"
codesign --verify --deep --strict --all-architectures --verbose=2 "$work/$app"
cmp "$app/Contents/MacOS/Drawer" "$work/$app/Contents/MacOS/Drawer"
hdiutil detach "$mount"
mv "$work/$name.dmg" "$name.dmg"
ls -lh "$name.dmg"
