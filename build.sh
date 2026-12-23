#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
cd "$DIR"

SDK_VERSION="$(xcrun --sdk macosx --show-sdk-version 2>/dev/null || true)"
MIN_MACOS_VERSION="$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$DIR/Info.plist" 2>/dev/null || echo "13.0")"
LINKER_ARGS=(-Xlinker -dead_strip)
if [ -n "$SDK_VERSION" ]; then
    LINKER_ARGS+=(-Xlinker -platform_version -Xlinker macos -Xlinker "$MIN_MACOS_VERSION" -Xlinker "$SDK_VERSION")
fi

echo "==> Building Gamepad Battery (release, size-optimized, dead-stripped, SDK ${SDK_VERSION:-default})..."
swift build -c release -Xswiftc -Osize "${LINKER_ARGS[@]}"

APP_NAME="Gamepad Battery.app"
APP_DIR="$DIR/build/$APP_NAME"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "==> Packaging into $APP_NAME..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"

cp "$DIR/.build/release/GamepadBattery" "$MACOS_DIR/GamepadBattery"
chmod +x "$MACOS_DIR/GamepadBattery"
strip -rSTx "$MACOS_DIR/GamepadBattery"
cp "$DIR/Info.plist" "$CONTENTS_DIR/Info.plist"

if [ -d "$DIR/assets/GamepadBattery.icon" ]; then
    if xcrun --find actool >/dev/null 2>&1; then
        echo "==> Compiling the Light, Dark, Clear, and Tinted app icon variants..."
        PARTIAL_PLIST="$(mktemp "$APP_DIR/icon-partial.XXXXXX")"
        xcrun actool "$DIR/assets/GamepadBattery.icon" \
            --compile "$RESOURCES_DIR" \
            --platform macosx \
            --minimum-deployment-target 13.0 \
            --app-icon GamepadBattery \
            --compress-pngs \
            --enable-on-demand-resources NO \
            --development-region en \
            --target-device mac \
            --output-partial-info-plist "$PARTIAL_PLIST" \
            --output-format human-readable-text
        /usr/libexec/PlistBuddy -c "Delete :CFBundleIconFile" "$CONTENTS_DIR/Info.plist" 2>/dev/null || true
        /usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$CONTENTS_DIR/Info.plist" 2>/dev/null || true
        /usr/libexec/PlistBuddy -c "Merge \"$PARTIAL_PLIST\"" "$CONTENTS_DIR/Info.plist"
        rm -f "$PARTIAL_PLIST"
    elif [ "${CI:-}" = "true" ]; then
        echo "Error: Xcode with actool is required to build the dynamic app icon." >&2
        exit 1
    else
        echo "Warning: actool is unavailable; using the legacy static icon for this local build." >&2
    fi
fi

# Prefer actool's compact ICNS fallback while keeping all four appearances in
# Assets.car. Copy the larger static icon only when this machine lacks actool.
if [ ! -f "$RESOURCES_DIR/GamepadBattery.icns" ] && [ -f "$DIR/AppIcon.icns" ]; then
    cp "$DIR/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

echo "==> Ad-hoc code signing..."
codesign --force --deep --sign - "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"

echo "==> Successfully created $APP_DIR"
echo "==> To run: open \"$APP_DIR\""
