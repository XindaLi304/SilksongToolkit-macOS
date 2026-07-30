#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
BUILD_DIR="$ROOT_DIR/.build/release"
DIST_DIR="$ROOT_DIR/dist"

"$ROOT_DIR/scripts/build_app.sh"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
    "$ROOT_DIR/Resources/Info.plist")"
RELEASE_NAME="SilksongTrainer-${VERSION}-macOS-universal"
STAGE_DIR="$BUILD_DIR/$RELEASE_NAME"
ARCHIVE_NAME="$RELEASE_NAME.zip"
ARCHIVE="$DIST_DIR/$ARCHIVE_NAME"

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
/usr/bin/ditto "$DIST_DIR/丝之歌修改器.app" "$STAGE_DIR/丝之歌修改器.app"
cp "$ROOT_DIR/Resources/首次使用.txt" "$STAGE_DIR/"
cp "$ROOT_DIR/README.md" "$STAGE_DIR/README.md"
cp "$ROOT_DIR/Resources/UserGuide.md" "$STAGE_DIR/README.en.md"
cp "$ROOT_DIR/Resources/THIRD_PARTY_NOTICES.md" "$STAGE_DIR/"

rm -f "$ARCHIVE" "$ARCHIVE.sha256"
/usr/bin/ditto -c -k --keepParent "$STAGE_DIR" "$ARCHIVE"
(
    cd "$DIST_DIR"
    shasum -a 256 "$ARCHIVE_NAME" > "$ARCHIVE_NAME.sha256"
)

echo "$ARCHIVE"
echo "$ARCHIVE.sha256"
