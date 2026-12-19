#!/usr/bin/env bash
set -euo pipefail

# Builds an unsigned iOS .ipa (EvolithVPN-<version>-iOS-unsigned.ipa) on macOS.
# The caller can then re-sign the .ipa with their own Apple certificate and
# provisioning profile (e.g. via fastlane, zsign, Sideloadly, or AltStore).

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/app"
CORE_DIR="$ROOT_DIR/core"
DIST_DIR="$ROOT_DIR/dist"

VERSION="$(grep '^version:' "$APP_DIR/pubspec.yaml" | awk '{print $2}' | cut -d'+' -f1)"
OUT_IPA="$DIST_DIR/EvolithVPN-${VERSION}-iOS-unsigned.ipa"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: Building an iOS .ipa requires macOS with Xcode." >&2
  exit 1
fi

if ! command -v gomobile >/dev/null 2>&1; then
  echo "Error: gomobile is not installed (go install golang.org/x/mobile/cmd/gomobile@latest)." >&2
  exit 1
fi

mkdir -p "$DIST_DIR" "$APP_DIR/ios/Frameworks"

echo "==> Building Core.xcframework via gomobile..."
(
  cd "$CORE_DIR"
  gomobile bind -target=ios -o "$APP_DIR/ios/Frameworks/Core.xcframework" ./mobile
)

echo "==> Running flutter pub get & gen-l10n..."
(
  cd "$APP_DIR"
  flutter pub get
  flutter gen-l10n
  flutter build ios --release --no-codesign --dart-define=APP_VERSION="$VERSION"
)

APP_PATH="$APP_DIR/build/ios/iphoneos/Runner.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "Error: $APP_PATH was not produced." >&2
  exit 1
fi

if [[ ! -d "$APP_PATH/PlugIns/PacketTunnel.appex" ]]; then
  echo "Error: the PacketTunnel extension is missing from $APP_PATH/PlugIns." >&2
  exit 1
fi
if [[ ! -d "$APP_PATH/Frameworks/Core.framework" ]]; then
  echo "Error: Core.framework is missing from $APP_PATH/Frameworks." >&2
  exit 1
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/Payload"
cp -R "$APP_PATH" "$WORK_DIR/Payload/Runner.app"
rm -rf "$WORK_DIR/Payload/Runner.app/_CodeSignature"

rm -f "$OUT_IPA"
(
  cd "$WORK_DIR"
  zip -qry "$OUT_IPA" Payload
)

echo "Built unsigned IPA: $OUT_IPA"
