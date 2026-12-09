#!/bin/zsh
set -eu
cd "${0:A:h:h}"
out="${1:-$PWD/dist}"
mkdir -p "$out"
out="${out:A}"
result="$out/Antigravity 中文启动安装器.dmg"
[[ ! -e "$result" ]] || { print -u2 '输出目录已有安装包，请改用空目录。'; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
installer="$tmp/image/安装 Antigravity 中文启动.app/Contents"
r="$installer/Resources"
template="$r/LauncherTemplate/Contents"
mkdir -p "$installer/MacOS" "$template/MacOS" "$template/Resources" "$tmp/Icon.iconset"
for arch in arm64 x86_64; do
  /usr/bin/xcrun swiftc -O -target "$arch-apple-macos14.0" installer/Packages.swift installer/main.swift -o "$tmp/$arch"
done
/usr/bin/lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$installer/MacOS/Installer"
cp "$installer/MacOS/Installer" "$template/Resources/PackageHelper"
for n in 16 32 128 256 512; do
  for s in 1 2; do
    suffix=""; [[ $s == 1 ]] || suffix='@2x'
    /usr/bin/sips -z $((n*s)) $((n*s)) -s format png art/icon.png --out "$tmp/Icon.iconset/icon_${n}x${n}$suffix.png" >/dev/null
  done
done
/usr/bin/iconutil -c icns "$tmp/Icon.iconset" -o "$r/HanDock.icns"
cp "$r/HanDock.icns" "$template/Resources/"
cp src/{session.cjs,Info.plist} "$template/Resources/"
mv "$template/Resources/Info.plist" "$template/Info.plist"
/usr/bin/install -m 755 installer/Launcher "$template/MacOS/HanDock"
cp LICENSE THIRD_PARTY.md licenses/upstream-MIT.txt "$template/Resources/"
cp LICENSE THIRD_PARTY.md licenses/upstream-MIT.txt "$r/"
cp installer/Info.plist "$installer/Info.plist"
/usr/bin/codesign --force --sign - "$template/Resources/PackageHelper"
/usr/bin/codesign --force --sign - "$tmp/image/安装 Antigravity 中文启动.app"
/usr/bin/codesign --verify --strict "$tmp/image/安装 Antigravity 中文启动.app"
/usr/bin/hdiutil create -quiet -fs HFS+ -volname 'Antigravity 中文启动安装器' -srcfolder "$tmp/image" -format UDZO "$tmp/review.dmg"
/usr/bin/hdiutil verify -quiet "$tmp/review.dmg"
mv "$tmp/review.dmg" "$result"
print "$result"
