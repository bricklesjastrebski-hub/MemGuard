#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_NAME="内存管家"
APP_BUNDLE="$BUILD_DIR/${APP_NAME}.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"
ICON_GEN_BIN="/tmp/memguard_icon_gen"

rm -rf "$APP_BUNDLE" "$BUILD_DIR/AppIcon.iconset"
mkdir -p "$MACOS_DIR" "$RES_DIR" /tmp/memguard-module-cache

echo "Generating Apple HIG + Ins minimalist icon..."
TMPDIR=/tmp swiftc \
    -O \
    -module-cache-path /tmp/memguard-module-cache \
    -target arm64-apple-macos13.0 \
    -framework AppKit \
    -framework CoreGraphics \
    "$ROOT_DIR/Scripts/generate_icon.swift" \
    -o "$ICON_GEN_BIN"

"$ICON_GEN_BIN" "$RES_DIR/AppIcon.icns" "$BUILD_DIR/icon_preview.png"
rm -f "$ICON_GEN_BIN"

echo "Compiling SwiftUI macOS App..."
TMPDIR=/tmp swiftc \
    -O \
    -module-cache-path /tmp/memguard-module-cache \
    -target arm64-apple-macos13.0 \
    -parse-as-library \
    -framework AppKit \
    -framework SwiftUI \
    -framework Combine \
    -framework UniformTypeIdentifiers \
    "$ROOT_DIR/Sources/MemoryMonitor.swift" \
    "$ROOT_DIR/Sources/ContentView.swift" \
    "$ROOT_DIR/Sources/MemGuardApp.swift" \
    -o "$MACOS_DIR/MemGuard"

cat > "$CONTENTS/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>zh_CN</string>
	<key>CFBundleDisplayName</key>
	<string>内存管家</string>
	<key>CFBundleExecutable</key>
	<string>MemGuard</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>CFBundleIdentifier</key>
	<string>com.local.memguard</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>内存管家</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0.1</string>
	<key>CFBundleVersion</key>
	<string>2</string>
	<key>LSMinimumSystemVersion</key>
	<string>13.0</string>
	<key>LSUIElement</key>
	<false/>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
EOF

echo "Built successfully: $APP_BUNDLE"
