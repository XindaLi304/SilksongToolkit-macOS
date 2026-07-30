#!/bin/sh
set -eu

ss_msg() {
    if [ "${SILKSONG_TRAINER_LANGUAGE:-zh-Hans}" = "en" ]; then
        printf '%s\n' "$2"
    else
        printf '%s\n' "$1"
    fi
}

if [ "$#" -ne 1 ]; then
    ss_msg "用法：uninstall_damage_mod.sh GAME_ROOT" \
           "Usage: uninstall_damage_mod.sh GAME_ROOT" >&2
    exit 64
fi

GAME_ROOT="$1"
PLUGIN_DIR="$GAME_ROOT/BepInEx/plugins/SilksongTrainerDamage"
CONFIG_FILE="$GAME_ROOT/BepInEx/config/stebars.silksong.double-damage.cfg"

# 只删除本修改器安装的攻击插件；保留共享运行库，并把配置同步回原版 1 倍。
rm -f "$PLUGIN_DIR/DoubleDamage.dll" \
      "$PLUGIN_DIR/DoubleDamage.dll.silksongtrainer-disabled"
rmdir "$PLUGIN_DIR" 2>/dev/null || true
rm -f "$GAME_ROOT/.silksong_trainer_damage"
if [ -f "$CONFIG_FILE" ]; then
    /usr/bin/sed -i '' -E \
        's/^PlayerDamageMultiplier[[:space:]]*=.*/PlayerDamageMultiplier = 1/' \
        "$CONFIG_FILE"
fi

ss_msg "攻击增强插件已关闭，攻击倍率已恢复为原版 1 倍；BepInEx 共享运行库已保留。" \
       "Damage boost disabled and the multiplier restored to the original 1×; the shared BepInEx runtime was retained."
