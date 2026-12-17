#!/bin/bash
# Build MetalFX Screen Upscaler into a native .app bundle.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD="$ROOT/build"
APP="$BUILD/MetalFX Screen Upscaler.app"
BIN="MetalFXUpscaler"

rm -rf "$BUILD"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"

echo "Compiling Swift sources…"
swiftc \
  -O \
  -swift-version 5 \
  -target arm64-apple-macos14.0 \
  -framework Metal \
  -framework MetalKit \
  -framework MetalFX \
  -framework ScreenCaptureKit \
  -framework CoreVideo \
  -framework CoreMedia \
  -framework AppKit \
  -o "$APP/Contents/MacOS/$BIN" \
  "$ROOT/Sources/"*.swift

echo "Signing (ad-hoc)…"
codesign --force --sign - "$APP"

echo "Built: $APP"