#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
cd "$ROOT_DIR"

SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
BUILD_DIR="$ROOT_DIR/.build/native"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/丝之歌修改器.app"
FLIGHT_PAYLOAD_DIR="$ROOT_DIR/.build/flight-payload"
COMMON_FLAGS=(-arch arm64 -arch x86_64 -fobjc-arc -fmodules -fmodules-cache-path="$BUILD_DIR/module-cache" -O2 -Wall -Wextra -Werror -isysroot "$SDK_PATH" -mmacosx-version-min=13.0 -I "$ROOT_DIR/Sources/Native")

mkdir -p "$BUILD_DIR" "$DIST_DIR"
"$ROOT_DIR/scripts/fetch_flight_assets.sh" >/dev/null
"$ROOT_DIR/scripts/build_boss_practice_bridge.sh" >/dev/null

clang "${COMMON_FLAGS[@]}" \
    -framework Foundation \
    "$ROOT_DIR/Sources/Native/SilksongCore.m" \
    "$ROOT_DIR/Sources/Native/TrainerCLI.m" \
    -o "$BUILD_DIR/SilksongTrainerCLI"

clang "${COMMON_FLAGS[@]}" \
    -framework Cocoa \
    "$ROOT_DIR/Sources/Native/SilksongCore.m" \
    "$ROOT_DIR/Sources/Native/TrainerApp.m" \
    -o "$BUILD_DIR/SilksongTrainerApp"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" \
         "$APP_DIR/Contents/Resources/FlightTools" \
         "$APP_DIR/Contents/Resources/BossPracticePayload"
cp "$BUILD_DIR/SilksongTrainerApp" "$APP_DIR/Contents/MacOS/SilksongTrainerApp"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$BUILD_DIR/SilksongTrainerCLI" "$DIST_DIR/SilksongTrainerCLI"
/usr/bin/ditto "$FLIGHT_PAYLOAD_DIR" "$APP_DIR/Contents/Resources/FlightPayload"
cp "$ROOT_DIR/scripts/install_flight_mod.sh" \
   "$ROOT_DIR/scripts/uninstall_flight_mod.sh" \
   "$ROOT_DIR/scripts/install_damage_mod.sh" \
   "$ROOT_DIR/scripts/uninstall_damage_mod.sh" \
   "$ROOT_DIR/scripts/install_boss_practice_mod.sh" \
   "$ROOT_DIR/scripts/runtime_plugin_mode.sh" \
   "$ROOT_DIR/scripts/launch_flight_game.sh" \
   "$APP_DIR/Contents/Resources/FlightTools/"
cp "$ROOT_DIR/.build/boss-practice-bridge/SilksongTrainerBossPractice.dll" \
   "$APP_DIR/Contents/Resources/BossPracticePayload/"
cp "$ROOT_DIR/Resources/THIRD_PARTY_NOTICES.md" "$APP_DIR/Contents/Resources/"
cp "$ROOT_DIR/README.md" "$APP_DIR/Contents/Resources/使用说明.md"
cp "$ROOT_DIR/Resources/UserGuide.md" "$APP_DIR/Contents/Resources/UserGuide.md"
cp "$ROOT_DIR/Resources/首次使用.txt" "$APP_DIR/Contents/Resources/"
chmod +x "$APP_DIR/Contents/Resources/FlightTools/"*.sh \
         "$APP_DIR/Contents/Resources/FlightPayload/run_bepinex.sh"

codesign --force --deep --sign - "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"
file "$APP_DIR/Contents/MacOS/SilksongTrainerApp" | grep -q "universal binary"
file "$DIST_DIR/SilksongTrainerCLI" | grep -q "universal binary"

echo "$APP_DIR"
