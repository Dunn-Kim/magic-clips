#!/bin/sh
# Magic Clip.app을 만든다. SwiftUI 매크로 플러그인이 CLT에 없어 Xcode 툴체인으로 빌드한다(xcode-select 설정은 건드리지 않음).
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
# 컴파일러가 지역화 키(보간은 %lld 같은 형식 지정자로 바뀐 형태)를 .build/locstrings에 뽑는다.
# 빌드도 CPU를 다 쓰지 않게 병렬 작업 수를 코어의 70%로 묶는다(앱의 CPU 상한과 같은 기준).
swift build -c release --product MagicClip -j "$(( $(sysctl -n hw.ncpu) * 7 / 10 ))" \
    -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$PWD/.build/locstrings"
# 영어 번역이 빠진 문자열이 있으면 멈춘다. 영어 UI에 한국어가 섞여 배포되지 않게 한다.
plutil -convert json -o .build/en-strings.json assets/en.lproj/Localizable.strings
python3 - <<'PY'
import glob, json, os, sys
# 옮기거나 지운 소스 파일이 예전 빌드에 남긴 키는 세지 않는다(.stringsdata에 원본 경로가 들어 있다).
data = [json.load(open(f)) for f in glob.glob(".build/locstrings/*.stringsdata")]
keys = {e["key"] for d in data if os.path.exists(d["source"]) for e in d["tables"].get("Localizable", [])}
if not keys:
    sys.exit("지역화 키를 뽑지 못함. .build/release를 지우고 다시 실행하세요")
missing = sorted(keys - json.load(open(".build/en-strings.json")).keys())
if missing:
    sys.exit("assets/en.lproj/Localizable.strings에 번역 없음:\n" + "\n".join(json.dumps(k, ensure_ascii=False) for k in missing))
PY

app="Magic Clip.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/MagicClip" "$app/Contents/MacOS/"
# 아이콘을 바꾸려면 scripts/make-icon.swift를 고치고 `swift scripts/make-icon.swift`로 다시 만든다.
cp assets/AppIcon.icns "$app/Contents/Resources/"
cp -R assets/*.lproj "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- 한국어·영어 외 언어를 쓰는 사용자에게는 영어로 보인다. -->
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleExecutable</key><string>MagicClip</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>local.magic-clip</string>
    <key>CFBundleName</key><string>Magic Clip</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.6</string>
    <key>CFBundleVersion</key><string>7</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
</dict>
</plist>
EOF
codesign --force --sign - "$app"
echo "$app"
