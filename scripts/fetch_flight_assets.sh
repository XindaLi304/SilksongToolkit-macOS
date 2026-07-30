#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
CACHE_DIR="$ROOT_DIR/.build/vendor"
WORK_DIR="$ROOT_DIR/.build/flight-vendor"
PAYLOAD_DIR="$ROOT_DIR/.build/flight-payload"

BEPINEX_ARCHIVE="$CACHE_DIR/BepInExPack_Silksong-5.4.2304.zip"
NOCLIP_ARCHIVE="$CACHE_DIR/HKS_NoClip-0.2.23.zip"
UTILS_ARCHIVE="$CACHE_DIR/BepinExUtils-1.0.0.zip"
DAMAGE_ARCHIVE="$CACHE_DIR/IncreasePlayerDamage-1.0.0.zip"

mkdir -p "$CACHE_DIR" "$WORK_DIR" "$PAYLOAD_DIR"

download_verified() {
    local url="$1"
    local destination="$2"
    local expected="$3"
    local actual=""

    if [[ -f "$destination" ]]; then
        actual="$(shasum -a 256 "$destination" | awk '{print $1}')"
    fi
    if [[ "$actual" == "$expected" ]]; then
        return
    fi

    local temporary="${destination}.download"
    curl -L --retry 3 --fail --silent --show-error "$url" -o "$temporary"
    actual="$(shasum -a 256 "$temporary" | awk '{print $1}')"
    if [[ "$actual" != "$expected" ]]; then
        echo "资源校验失败：$(basename "$destination")" >&2
        echo "预期 $expected，实际 $actual" >&2
        return 1
    fi
    mv "$temporary" "$destination"
}

download_verified \
    "https://thunderstore.io/package/download/BepInEx/BepInExPack_Silksong/5.4.2304/" \
    "$BEPINEX_ARCHIVE" \
    "597edde201ed61438efcccc2a00a6829cc4b3ba816f9bdfeaf26054efd893f6d"
download_verified \
    "https://thunderstore.io/package/download/ykysnk/HKS_NoClip/0.2.23/" \
    "$NOCLIP_ARCHIVE" \
    "609dc1091f5975526cf94c3ae95f8e67ffa9c241b7e8aab762dc1d0ba2681d84"
download_verified \
    "https://thunderstore.io/package/download/ykysnk/BepinExUtils/1.0.0/" \
    "$UTILS_ARCHIVE" \
    "db3237a7c7c7691ccd4e4782888328ccd63477bc1cf6a3dd17ae2e7d0faba07c"
download_verified \
    "https://thunderstore.io/package/download/stebars/IncreasePlayerDamage/1.0.0/" \
    "$DAMAGE_ARCHIVE" \
    "70ed5b768fa9a9b613ad6bc1fd1497d46a458381cd6ea9aec16247852f4a47f4"

rm -rf "$WORK_DIR" "$PAYLOAD_DIR"
mkdir -p "$WORK_DIR/bepinex" "$WORK_DIR/noclip" "$WORK_DIR/utils" "$WORK_DIR/damage" "$PAYLOAD_DIR"
unzip -q "$BEPINEX_ARCHIVE" -d "$WORK_DIR/bepinex"
unzip -q "$NOCLIP_ARCHIVE" -d "$WORK_DIR/noclip"
unzip -q "$UTILS_ARCHIVE" -d "$WORK_DIR/utils"
unzip -q "$DAMAGE_ARCHIVE" -d "$WORK_DIR/damage"

/usr/bin/ditto "$WORK_DIR/bepinex/BepInExPack" "$PAYLOAD_DIR"
mkdir -p "$PAYLOAD_DIR/BepInEx/plugins/SilksongTrainerFlight" \
         "$PAYLOAD_DIR/BepInEx/plugins/SilksongTrainerDamage" \
         "$PAYLOAD_DIR/BepInEx/config" \
         "$PAYLOAD_DIR/Licenses"
cp "$WORK_DIR/noclip/HKS-NoClip.dll" \
   "$WORK_DIR/utils/BepInExUtils.dll" \
   "$PAYLOAD_DIR/BepInEx/plugins/SilksongTrainerFlight/"
cp "$ROOT_DIR/Resources/FlightConfig.cfg" \
   "$PAYLOAD_DIR/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
cp "$WORK_DIR/damage/DoubleDamage.dll" \
   "$PAYLOAD_DIR/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"
cp "$ROOT_DIR/Resources/DamageConfig.cfg" \
   "$PAYLOAD_DIR/BepInEx/config/stebars.silksong.double-damage.cfg"
cp "$WORK_DIR/damage/README.md" \
   "$PAYLOAD_DIR/Licenses/IncreasePlayerDamage-README.md"
cp "$WORK_DIR/noclip/LICENSE" "$PAYLOAD_DIR/Licenses/HKS-NoClip-LICENSE.txt"
cp "$WORK_DIR/utils/LICENSE" "$PAYLOAD_DIR/Licenses/BepInExUtils-LICENSE.txt"
cp "$ROOT_DIR/Resources/THIRD_PARTY_NOTICES.md" "$PAYLOAD_DIR/Licenses/THIRD_PARTY_NOTICES.md"
chmod +x "$PAYLOAD_DIR/run_bepinex.sh"

test -f "$PAYLOAD_DIR/BepInEx/core/BepInEx.dll"
test -f "$PAYLOAD_DIR/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"
test -f "$PAYLOAD_DIR/BepInEx/plugins/SilksongTrainerFlight/BepInExUtils.dll"
test -f "$PAYLOAD_DIR/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"
test -f "$PAYLOAD_DIR/libdoorstop.dylib"
test -x "$PAYLOAD_DIR/run_bepinex.sh"

echo "$PAYLOAD_DIR"
