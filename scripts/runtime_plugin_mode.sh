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
    ss_msg "用法：runtime_plugin_mode.sh GAME_ROOT MODE prepare|restore" \
           "Usage: runtime_plugin_mode.sh GAME_ROOT MODE prepare|restore" >&2
    exit 64
fi

GAME_ROOT="$1"
MODE="$2"
ACTION="$3"
SUFFIX=".silksongtrainer-disabled"
FLIGHT_PLUGIN="$GAME_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"
FLIGHT_DEPENDENCY="$GAME_ROOT/BepInEx/plugins/SilksongTrainerFlight/BepInExUtils.dll"
DAMAGE_PLUGIN="$GAME_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"
BOSS_RUNTIME="$GAME_ROOT/BepInEx/plugins/SilksongTrainerBossPractice/PantheonOfPharloom.dll"
BOSS_BRIDGE="$GAME_ROOT/BepInEx/plugins/SilksongTrainerBossPractice/SilksongTrainerBossPractice.dll"
FLIGHT_CONFIG="$GAME_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"

restore_one() {
    target="$1"
    disabled="${target}${SUFFIX}"
    if [ -f "$disabled" ]; then
        if [ -f "$target" ]; then
            rm -f "$disabled"
        else
            mv "$disabled" "$target"
        fi
    fi
}

disable_one() {
    target="$1"
    if [ -f "$target" ]; then
        mv -f "$target" "${target}${SUFFIX}"
    fi
}

restore_all() {
    restore_one "$FLIGHT_PLUGIN"
    restore_one "$FLIGHT_DEPENDENCY"
    restore_one "$DAMAGE_PLUGIN"
    restore_one "$BOSS_RUNTIME"
    restore_one "$BOSS_BRIDGE"
}

restore_all
if [ "$ACTION" = "restore" ]; then
    exit 0
fi
if [ "$ACTION" != "prepare" ]; then
    ss_msg "未知的插件切换操作：$ACTION" \
           "Unknown plugin-switch action: $ACTION" >&2
    exit 64
fi

case "$MODE" in
    flight)
        if [ ! -f "$FLIGHT_PLUGIN" ] || [ ! -f "$FLIGHT_DEPENDENCY" ]; then
            ss_msg "飞行模块尚未安装。" "The flight module is not installed." >&2
            exit 66
        fi
        if [ -f "$FLIGHT_CONFIG" ]; then
            if grep -q '^QuickToggleNoClip[[:space:]]*=' "$FLIGHT_CONFIG"; then
                /usr/bin/sed -i '' -E \
                    's/^QuickToggleNoClip[[:space:]]*=.*/QuickToggleNoClip = true/' \
                    "$FLIGHT_CONFIG"
            else
                printf '\nQuickToggleNoClip = true\n' >> "$FLIGHT_CONFIG"
            fi
            if grep -q '^QuickToggleNoClipWaitTime[[:space:]]*=' "$FLIGHT_CONFIG"; then
                /usr/bin/sed -i '' -E \
                    's/^QuickToggleNoClipWaitTime[[:space:]]*=.*/QuickToggleNoClipWaitTime = 2/' \
                    "$FLIGHT_CONFIG"
            else
                printf '\nQuickToggleNoClipWaitTime = 2\n' >> "$FLIGHT_CONFIG"
            fi
        fi
        disable_one "$DAMAGE_PLUGIN"
        disable_one "$BOSS_RUNTIME"
        disable_one "$BOSS_BRIDGE"
        ;;
    damage)
        if [ ! -f "$DAMAGE_PLUGIN" ]; then
            ss_msg "攻击增强模块尚未安装。" "The damage boost module is not installed." >&2
            exit 66
        fi
        disable_one "$FLIGHT_PLUGIN"
        disable_one "$FLIGHT_DEPENDENCY"
        disable_one "$BOSS_RUNTIME"
        disable_one "$BOSS_BRIDGE"
        ;;
    boss)
        if [ ! -f "$BOSS_RUNTIME" ] || [ ! -f "$BOSS_BRIDGE" ]; then
            ss_msg "Boss 训练模块尚未安装。" "The Boss practice module is not installed." >&2
            exit 66
        fi
        disable_one "$FLIGHT_PLUGIN"
        disable_one "$FLIGHT_DEPENDENCY"
        disable_one "$DAMAGE_PLUGIN"
        ;;
    *)
        ss_msg "未知的运行模式：$MODE" "Unknown runtime mode: $MODE" >&2
        exit 64
        ;;
esac
