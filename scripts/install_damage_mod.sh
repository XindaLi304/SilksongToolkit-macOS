#!/bin/sh
set -eu

ss_msg() {
    if [ "${SILKSONG_TRAINER_LANGUAGE:-zh-Hans}" = "en" ]; then
        printf '%s\n' "$2"
    else
        printf '%s\n' "$1"
    fi
}

if [ "$#" -ne 3 ]; then
    ss_msg "用法：install_damage_mod.sh GAME_ROOT PAYLOAD_ROOT MULTIPLIER" \
           "Usage: install_damage_mod.sh GAME_ROOT PAYLOAD_ROOT MULTIPLIER" >&2
    exit 64
fi

GAME_ROOT="$1"
PAYLOAD_ROOT="$2"
MULTIPLIER="$3"
GAME_APP="$GAME_ROOT/Hollow Knight Silksong.app"
PLUGIN_DIR="$GAME_ROOT/BepInEx/plugins/SilksongTrainerDamage"
CONFIG_FILE="$GAME_ROOT/BepInEx/config/stebars.silksong.double-damage.cfg"

if [ ! -d "$GAME_APP" ]; then
    ss_msg "找不到游戏：$GAME_APP" "Game not found: $GAME_APP" >&2
    exit 66
fi
if [ ! -f "$PAYLOAD_ROOT/BepInEx/core/BepInEx.dll" ] || \
   [ ! -f "$PAYLOAD_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll" ]; then
    ss_msg "应用内的攻击增强资源不完整，请重新构建修改器。" \
           "The damage boost resources in the app are incomplete. Rebuild the toolkit." >&2
    exit 69
fi
if ! LC_ALL=C awk -v value="$MULTIPLIER" 'BEGIN {
    if (value !~ /^[0-9]+([.][0-9]+)?$/) exit 1
    number = value + 0
    exit !(number >= 1 && number <= 100)
}'; then
    ss_msg "攻击倍率必须是 1–100 之间的数字。" \
           "The damage multiplier must be a number from 1 to 100." >&2
    exit 65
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
cp "$PAYLOAD_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll" \
   "$PLUGIN_DIR/DoubleDamage.dll"
rm -f "$PLUGIN_DIR/DoubleDamage.dll.silksongtrainer-disabled"
printf '%s\n' \
    '[General]' \
    '' \
    '## Player damage multiplier; 1 is original damage, 2 is double damage.' \
    "PlayerDamageMultiplier = $MULTIPLIER" \
    > "$CONFIG_FILE"

printf '%s\n' \
    'owner=SilksongTrainer' \
    'damage_plugin=IncreasePlayerDamage-1.0.0' \
    "multiplier=$MULTIPLIER" \
    'loader=BepInExPack-Silksong-5.4.2304' \
    > "$GAME_ROOT/.silksong_trainer_damage"

test -f "$PLUGIN_DIR/DoubleDamage.dll"
grep -q "PlayerDamageMultiplier = $MULTIPLIER" "$CONFIG_FILE"
ss_msg "攻击增强已安装，伤害倍率为 ${MULTIPLIER} 倍。请使用“攻击增强启动游戏”。" \
       "Damage boost installed at ${MULTIPLIER}×. Use “Launch with Damage Boost”."
