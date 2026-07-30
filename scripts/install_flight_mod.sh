#!/bin/sh
set -eu

ss_msg() {
    if [ "${SILKSONG_TRAINER_LANGUAGE:-zh-Hans}" = "en" ]; then
        printf '%s\n' "$2"
    else
        printf '%s\n' "$1"
    fi
}

if [ "$#" -ne 2 ]; then
    ss_msg "用法：install_flight_mod.sh GAME_ROOT PAYLOAD_ROOT" \
           "Usage: install_flight_mod.sh GAME_ROOT PAYLOAD_ROOT" >&2
    exit 64
fi

GAME_ROOT="$1"
PAYLOAD_ROOT="$2"
GAME_APP="$GAME_ROOT/Hollow Knight Silksong.app"
PLUGIN_DIR="$GAME_ROOT/BepInEx/plugins/SilksongTrainerFlight"

if [ ! -d "$GAME_APP" ]; then
    ss_msg "找不到游戏：$GAME_APP" "Game not found: $GAME_APP" >&2
    exit 66
fi
if [ ! -f "$PAYLOAD_ROOT/BepInEx/core/BepInEx.dll" ] || \
   [ ! -f "$PAYLOAD_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll" ]; then
    ss_msg "应用内的飞行资源不完整，请重新构建修改器。" \
           "The flight resources in the app are incomplete. Rebuild the toolkit." >&2
    exit 69
fi

# 只在没有现成运行库时安装 BepInEx 核心，避免覆盖用户已有的模组环境。
if [ ! -f "$GAME_ROOT/BepInEx/core/BepInEx.dll" ]; then
    /usr/bin/ditto "$PAYLOAD_ROOT/BepInEx/core" "$GAME_ROOT/BepInEx/core"
    /usr/bin/ditto "$PAYLOAD_ROOT/BepInEx/config" "$GAME_ROOT/BepInEx/config"
fi

for file in libdoorstop.dylib libdoorstop.so winhttp.dll doorstop_config.ini steam_appid.txt; do
    if [ ! -e "$GAME_ROOT/$file" ] && [ -e "$PAYLOAD_ROOT/$file" ]; then
        cp "$PAYLOAD_ROOT/$file" "$GAME_ROOT/$file"
    fi
done
if [ ! -e "$GAME_ROOT/run_bepinex.sh" ]; then
    cp "$PAYLOAD_ROOT/run_bepinex.sh" "$GAME_ROOT/run_bepinex.sh"
fi
chmod +x "$GAME_ROOT/run_bepinex.sh"

mkdir -p "$PLUGIN_DIR" "$GAME_ROOT/BepInEx/config"
cp "$PAYLOAD_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll" "$PLUGIN_DIR/HKS-NoClip.dll"
cp "$PAYLOAD_ROOT/BepInEx/plugins/SilksongTrainerFlight/BepInExUtils.dll" "$PLUGIN_DIR/BepInExUtils.dll"
rm -f "$PLUGIN_DIR/HKS-NoClip.dll.silksongtrainer-disabled" \
      "$PLUGIN_DIR/BepInExUtils.dll.silksongtrainer-disabled"
NOCLIP_CONFIG="$GAME_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
if [ ! -f "$NOCLIP_CONFIG" ]; then
    cp "$PAYLOAD_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg" \
       "$NOCLIP_CONFIG"
elif grep -q '^QuickToggleNoClipWaitTime[[:space:]]*=' "$NOCLIP_CONFIG"; then
    /usr/bin/sed -i '' -E \
        's/^QuickToggleNoClipWaitTime[[:space:]]*=.*/QuickToggleNoClipWaitTime = 2/' \
        "$NOCLIP_CONFIG"
else
    printf '\nQuickToggleNoClipWaitTime = 2\n' >> "$NOCLIP_CONFIG"
fi
if grep -q '^QuickToggleNoClip[[:space:]]*=' "$NOCLIP_CONFIG"; then
    /usr/bin/sed -i '' -E \
        's/^QuickToggleNoClip[[:space:]]*=.*/QuickToggleNoClip = true/' \
        "$NOCLIP_CONFIG"
else
    printf '\nQuickToggleNoClip = true\n' >> "$NOCLIP_CONFIG"
fi
if grep -q '^NoClipToggleKey[[:space:]]*=' "$NOCLIP_CONFIG"; then
    /usr/bin/sed -i '' -E \
        's/^NoClipToggleKey[[:space:]]*=.*/NoClipToggleKey = F6/' \
        "$NOCLIP_CONFIG"
else
    printf '\nNoClipToggleKey = F6\n' >> "$NOCLIP_CONFIG"
fi

printf '%s\n' \
    'owner=SilksongTrainer' \
    'flight_plugin=HKS-NoClip-0.2.23' \
    'dependency=BepInExUtils-1.0.0' \
    'loader=BepInExPack-Silksong-5.4.2304' \
    > "$GAME_ROOT/.silksong_trainer_flight"

test -f "$PLUGIN_DIR/HKS-NoClip.dll"
test -f "$PLUGIN_DIR/BepInExUtils.dll"
ss_msg "飞行模块已安装。手柄同时按住“上 + 跳跃”2 秒开启；请使用“飞行模式启动游戏”。" \
       "Flight module installed. On a controller, hold Up + Jump for 2 seconds to enable it; use “Launch in Flight Mode”."
