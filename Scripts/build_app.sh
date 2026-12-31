#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/DockMeo.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
SPRITES_SRC="$ROOT_DIR/Sources/DockMeoCore/Resources/Sprites"
SPRITES_DST="$RESOURCES_DIR/Sprites"
ICONSET_DIR="$DIST_DIR/AppIcon.iconset"
BASE_ICON_PNG="$DIST_DIR/AppIcon-1024.png"

echo "Building DockMeo v2 (release)..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="$BIN_DIR/DockMeo"
if [[ ! -x "$BIN_PATH" ]]; then
    echo "Release binary missing at $BIN_PATH" >&2
    exit 1
fi

rm -rf "$APP_BUNDLE" "$ICONSET_DIR" "$BASE_ICON_PNG"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$SPRITES_DST" "$ICONSET_DIR"

echo "Copying sprite atlases and SPM resource bundles..."
if [[ -d "$SPRITES_SRC" ]]; then
    cp -R "$SPRITES_SRC/"* "$SPRITES_DST/"
fi
for bundle_path in "$BIN_DIR"/*.bundle; do
    if [[ -d "$bundle_path" ]]; then
        cp -R "$bundle_path" "$RESOURCES_DIR/"
    fi
done

for required in calico_atlas.png ginger_atlas.png tuxedo_atlas.png scottishFold_atlas.png sprites_manifest.json; do
    if [[ ! -f "$SPRITES_DST/$required" ]]; then
        echo "Missing required sprite resource in bundle: $SPRITES_DST/$required" >&2
        exit 1
    fi
done

cp "$BIN_PATH" "$MACOS_DIR/DockMeo"
chmod +x "$MACOS_DIR/DockMeo"

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>vi</string>
    <key>CFBundleDisplayName</key>
    <string>DockMèo</string>
    <key>CFBundleExecutable</key>
    <string>DockMeo</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>dev.hino.dockmeo</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>DockMèo</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.0.0</string>
    <key>CFBundleVersion</key>
    <string>200</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

echo "Generating AppIcon.icns from hand-painted calico sit_idle_0..."
"$MACOS_DIR/DockMeo" --capture-verification-suite "$DIST_DIR/.icon-tmp" >/dev/null
cp "$DIST_DIR/.icon-tmp/06-appicon-liquid-glass.png" "$BASE_ICON_PNG"
rm -rf "$DIST_DIR/.icon-tmp"

for size in 16 32 128 256 512; do
    double_size=$((size * 2))
    sips -z "$size" "$size" "$BASE_ICON_PNG" --out "$ICONSET_DIR/icon_${size}x${size}.png" >/dev/null
    sips -z "$double_size" "$double_size" "$BASE_ICON_PNG" --out "$ICONSET_DIR/icon_${size}x${size}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR" "$BASE_ICON_PNG"

SIGN_ID="${CODESIGN_IDENTITY:--}"
echo "Code signing with identity: $SIGN_ID"
codesign --force --deep --sign "$SIGN_ID" "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "Built and verified: $APP_BUNDLE (2.0.0 / build 200)"
