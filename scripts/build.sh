#!/bin/bash
# Compile Canaille.app (Apple Silicon + Intel) et l'archive dans dist/.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=$(cat VERSION)
APP=dist/Canaille.app
rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

BINS=()
for arch in arm64 x86_64; do
  # -file-prefix-map : pas de chemin local dans le binaire.
  flags=(-c release --triple "$arch-apple-macosx13.0" --scratch-path ".build/$arch"
         -Xswiftc -gnone -Xswiftc -file-prefix-map -Xswiftc "$PWD=.")
  swift build "${flags[@]}"
  BINS+=("$(swift build "${flags[@]}" --show-bin-path)/Canaille")
done
lipo -create "${BINS[@]}" -output "$APP/Contents/MacOS/Canaille"
strip -S -x "$APP/Contents/MacOS/Canaille"

ICONS=dist/AppIcon.iconset
mkdir "$ICONS"
"$APP/Contents/MacOS/Canaille" --render "$PWD/dist/icon.png"
for s in 16 32 128 256 512; do
  sips -z $s $s dist/icon.png --out "$ICONS/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) dist/icon.png --out "$ICONS/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONS" -o "$APP/Contents/Resources/AppIcon.icns"
rm -r "$ICONS"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Canaille</string>
<key>CFBundleIdentifier</key><string>io.github.merlin-os.canaille</string>
<key>CFBundleName</key><string>Canaille</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSDesktopFolderUsageDescription</key><string>Pour que le raton range ton bureau, puis te le rende.</string>
<key>NSAppleEventsUsageDescription</key><string>Pour remettre les icônes du bureau exactement à leur place.</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
(cd dist && ditto -c -k --norsrc --noextattr --keepParent Canaille.app Canaille.zip && shasum -a 256 Canaille.zip > Canaille.zip.sha256)
echo "OK : dist/Canaille.zip ($VERSION)"
