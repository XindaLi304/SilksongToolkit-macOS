#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
    echo "用法：uninstall_flight_mod.sh GAME_ROOT" >&2
    exit 64
fi

GAME_ROOT="$1"
PLUGIN_DIR="$GAME_ROOT/BepInEx/plugins/SilksongTrainerFlight"

# 只删除本修改器安装的两个插件和标记；保留共享的 BepInEx 核心与用户配置。
rm -f "$PLUGIN_DIR/HKS-NoClip.dll" \
      "$PLUGIN_DIR/BepInExUtils.dll" \
      "$PLUGIN_DIR/HKS-NoClip.dll.silksongtrainer-disabled" \
      "$PLUGIN_DIR/BepInExUtils.dll.silksongtrainer-disabled"
rmdir "$PLUGIN_DIR" 2>/dev/null || true
rm -f "$GAME_ROOT/.silksong_trainer_flight"

echo "飞行插件已卸载；BepInEx 共享运行库和配置已保留。"
