#!/bin/bash
set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
ROOT_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"
APP_BUNDLE="$ROOT_DIR/Keystroke Forge.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RESOURCES_DIR="$APP_BUNDLE/Contents/Resources"

echo "==> Building Keystroke Forge for macOS (Apple Silicon)..."

mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"

cp "$ROOT_DIR/src/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/src/Resources/"*.json "$RESOURCES_DIR/" 2>/dev/null || true
cp "$ROOT_DIR/src/Resources/"*.wav "$RESOURCES_DIR/" 2>/dev/null || true
cp "$ROOT_DIR/src/Resources/AppIcon.icns" "$RESOURCES_DIR/" 2>/dev/null || true

swiftc -O -target arm64-apple-macos13.0 \
  -framework SwiftUI \
  -framework AppKit \
  -framework AVFoundation \
  -framework AudioToolbox \
  "$ROOT_DIR/src/Sources/SkeuoTheme.swift" \
  "$ROOT_DIR/src/Sources/SkeuoAudio.swift" \
  "$ROOT_DIR/src/Sources/AnalyticsManager.swift" \
  "$ROOT_DIR/src/Sources/AnalyticsView.swift" \
  "$ROOT_DIR/src/Sources/TypingTestView.swift" \
  "$ROOT_DIR/src/Sources/main.swift" \
  -o "$MACOS_DIR/Keystroke Forge"

xattr -cr "$APP_BUNDLE"
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Build successful: $APP_BUNDLE"
