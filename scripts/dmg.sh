#!/bin/sh
# 배포용 DMG를 만든다. 열면 Magic Clip.app과 Applications 바로가기가 보여 끌어다 놓아 설치한다.
set -eu
cd "$(dirname "$0")/.."
./scripts/bundle.sh
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "Magic Clip.app/Contents/Info.plist")
dmg="Magic-Clip-$version.dmg"
stage=$(mktemp -d)
trap 'rm -r "$stage"' EXIT
cp -R "Magic Clip.app" "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname "Magic Clip" -srcfolder "$stage" -format UDZO "$dmg"
echo "$dmg"
