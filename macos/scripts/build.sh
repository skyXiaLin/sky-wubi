#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
bash scripts/prepare_vendor.sh
EXPECTED=11d8dc663c6ec06d5ccb6111ba664a9e7b631b703ac6acd07cffbac664021850
ACTUAL=$(shasum -a 256 Vendor/rime-33e7814-macOS-universal.tar.bz2 | cut -d ' ' -f1)
[[ "$ACTUAL" == "$EXPECTED" ]] || { echo 'Rime archive checksum mismatch'; exit 1; }
mkdir -p build dist
RELEASE=$(mktemp -d "$ROOT/build/release.XXXXXX")
DATA="$RELEASE/data"
APP="$RELEASE/stage/Library/Input Methods/清五笔.app"
mkdir -p "$DATA/build" "$RELEASE/deploy-user" "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources/zh_CN.lproj" "$APP/Contents/Resources/en.lproj"
cp Resources/Rime/*.yaml "$DATA/"
python3 ../shared/dictionaries/stage_dictionaries.py \
    --wubi Vendor/rime-wubi-152a0d3f3efe40cae216d1e3b338242446848d07/wubi86.dict.yaml \
    --pinyin Vendor/rime-pinyin-simp-0c6861ef7420ee780270ca6d993d18d4101049d0/pinyin_simp.dict.yaml \
    --output "$DATA"
DYLD_LIBRARY_PATH="$ROOT/Vendor/dist/lib" Vendor/dist/bin/rime_deployer --build "$RELEASE/deploy-user" "$DATA" "$DATA/build"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/InfoPlist.strings "$APP/Contents/Resources/zh_CN.lproj/InfoPlist.strings"
cp Resources/InfoPlist.strings "$APP/Contents/Resources/en.lproj/InfoPlist.strings"
cp -R "$DATA" "$APP/Contents/Resources/Rime"
cp -R Resources/Licenses "$APP/Contents/Resources/Licenses"
cp Resources/使用说明.html "$APP/Contents/Resources/"
cp Resources/SkyWubiLogo.png "$APP/Contents/Resources/"
cp Vendor/dist/lib/librime.1.17.0.dylib "$APP/Contents/Frameworks/librime.1.dylib"
swift -module-cache-path "$ROOT/build/swift-cache" scripts/make_icon.swift "$RELEASE/icons"
iconutil -c icns "$RELEASE/icons/QingWubi.iconset" -o "$APP/Contents/Resources/QingWubi.icns"
cp "$RELEASE/icons/SkyWubiMenuColor.tiff" "$APP/Contents/Resources/"
swift -module-cache-path "$ROOT/build/swift-cache" tests/color_icon_test.swift "$APP/Contents/Resources/SkyWubiMenuColor.tiff" "$APP/Contents/Info.plist"
clang -fobjc-arc -O2 -Wall -Wextra -Werror -Wno-unused-parameter \
    -arch arm64 -arch x86_64 -mmacosx-version-min=13.0 \
    -framework Cocoa -framework InputMethodKit -framework Carbon \
    -I Vendor/dist/include Sources/QWEngine.m Sources/QWCandidatePanel.m Sources/QWInputController.m Sources/main.m \
    -L Vendor/dist/lib -lrime -Wl,-rpath,@executable_path/../Frameworks \
    -o "$APP/Contents/MacOS/QingWubi"
codesign --force --sign - --timestamp=none "$APP/Contents/Frameworks/librime.1.dylib"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
pkgbuild --analyze --root "$RELEASE/stage" "$RELEASE/components.plist"
/usr/libexec/PlistBuddy -c 'Set :0:BundleIsRelocatable false' "$RELEASE/components.plist"
pkgbuild --root "$RELEASE/stage" --component-plist "$RELEASE/components.plist" \
    --identifier org.qingwubi.pkg --version 1.2.6 --install-location / \
    "$ROOT/dist/sky五笔-1.2.6-Universal.pkg"
ditto -c -k --keepParent "$APP" "$ROOT/dist/sky五笔-1.2.6-免管理员手动安装.zip"
cp Resources/使用说明.html dist/使用说明.html
shasum -a 256 dist/*.pkg dist/*手动安装.zip > dist/SHA256SUMS.txt
echo "APP=$APP"
echo "构建完成；未安装、未注册、未切换输入法。"
