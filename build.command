#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
bundle="$PWD/build/Antigravity 中文启动.app"
[[ ! -e "$bundle" ]] || { print -u2 '请先移走 build 目录中的旧版Antigravity 中文启动.app，再重新构建。'; exit 1; }
print '选择启动器在 Finder 和 Dock 中显示的图标：'
print '  1  引语（项目自带，米白底蓝色引号）'
print '  2  使用这台 Mac 上的 Google Antigravity 原图标（仅供本机显示）'
while true; do
  printf '输入 1 或 2，直接回车选 1：'
  IFS= read -r choice || { print -u2 '已取消构建。'; exit 1; }
  case "$choice" in
    1|"") choice=1; break ;;
    2) break ;;
    *) print '请输入 1 或 2。' ;;
  esac
done
temp=$(mktemp -d "$PWD/build/.handock.XXXXXX")
trap 'rm -rf "$temp"' EXIT
contents="$temp/Antigravity 中文启动.app/Contents"
icons="$temp/HanDock.iconset"
mkdir -p "$contents/MacOS" "$contents/Resources" "$icons"
/usr/bin/install -m 755 src/HanDock "$contents/MacOS/HanDock"
cp src/{session.cjs,select-package.py} "$contents/Resources/"
# Finder does not inherit the shell PATH used for a local build.
if (( $+commands[node] )); then
  print -r -- "$commands[node]" > "$contents/Resources/node-path"
fi
cp LICENSE THIRD_PARTY.md licenses/upstream-MIT.txt "$contents/Resources/"
cp src/Info.plist "$contents/"
if [[ "$choice" == 1 ]]; then
  for size in 16 32 128 256 512; do
    for scale in 1 2; do
      suffix=""; [[ $scale == 1 ]] || suffix="@2x"
      /usr/bin/sips -z $((size*scale)) $((size*scale)) -s format png art/icon.png --out "$icons/icon_${size}x${size}$suffix.png" >/dev/null
    done
  done
  /usr/bin/iconutil -c icns "$icons" -o "$contents/Resources/HanDock.icns"
else
  google=/Applications/Antigravity.app/Contents
  name=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$google/Info.plist" 2>/dev/null) || name=""
  [[ -n "$name" && "$name" == "${name:t}" ]] || { print -u2 '未找到本机原图标。请确认原版已安装，或重新运行并选 1。'; exit 1; }
  [[ "$name" == *.icns ]] || name="$name.icns"
  original="$google/Resources/$name"
  [[ -r "$original" && "$(/usr/bin/head -c 4 "$original")" == icns ]] || { print -u2 '本机原图标不可用。请重新运行并选 1。'; exit 1; }
  /bin/cp "$original" "$contents/Resources/HanDock.icns"
fi
/usr/bin/codesign --force --sign - "$temp/Antigravity 中文启动.app"
/usr/bin/codesign --verify --strict "$temp/Antigravity 中文启动.app"
mv "$temp/Antigravity 中文启动.app" "$bundle"
print "$bundle"
