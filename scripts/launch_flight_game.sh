#!/bin/sh
set -eu

ss_text() {
    if [ "${SILKSONG_TRAINER_LANGUAGE:-zh-Hans}" = "en" ]; then
        printf '%s' "$2"
    else
        printf '%s' "$1"
    fi
}

if [ "$#" -lt 2 ]; then
    ss_text "用法：launch_flight_game.sh GAME_ROOT flight|damage|boss [GAME_ARGS...]" \
            "Usage: launch_flight_game.sh GAME_ROOT flight|damage|boss [GAME_ARGS...]" >&2
    printf '\n' >&2
    exit 64
fi

GAME_ROOT="$1"
MODE="$2"
shift 2
STEAM_CONNECTION_LOG="$HOME/Library/Application Support/Steam/logs/connection_log.txt"
LAUNCH_STATUS="$GAME_ROOT/BepInEx/SilksongTrainerLaunchStatus.txt"
MODE_HELPER="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/runtime_plugin_mode.sh"

write_status() {
    printf '%s\n' "$1" > "$LAUNCH_STATUS"
    printf '%s\n' "$1"
}

steam_running() {
    /usr/bin/pgrep -f '/Applications/Steam\.app/Contents/MacOS/steam_osx|/Steam/Steam\.AppBundle/Steam/Contents/MacOS/steam_osx' >/dev/null 2>&1
}

steam_logged_on() {
    [ -f "$STEAM_CONNECTION_LOG" ] || return 1
    last_state="$(awk '/\[(Logged On|Logged Off|Logging On|Logging Off),/{ state=$0 } END { print state }' "$STEAM_CONNECTION_LOG")"
    case "$last_state" in
        *"[Logged On,"*) return 0 ;;
        *) return 1 ;;
    esac
}

if [ ! -x "$GAME_ROOT/run_bepinex.sh" ] || [ ! -x "$MODE_HELPER" ]; then
    ss_text "运行时启动组件不完整，请重新安装修改器。" \
            "Runtime launch components are incomplete. Reinstall the toolkit." >&2
    printf '\n' >&2
    exit 66
fi
"$MODE_HELPER" "$GAME_ROOT" "$MODE" prepare
restore_plugins() {
    "$MODE_HELPER" "$GAME_ROOT" "$MODE" restore >/dev/null 2>&1 || true
}
trap restore_plugins EXIT HUP INT TERM
MACHINE_ARCH="$(/usr/bin/uname -m)"
if [ "$MACHINE_ARCH" = "arm64" ] && \
   ! /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1; then
    write_status "$(ss_text \
        "这台 Apple 芯片 Mac 尚未安装 Rosetta 2。请先运行：softwareupdate --install-rosetta" \
        "Rosetta 2 is not installed on this Apple silicon Mac. Run: softwareupdate --install-rosetta")" >&2
    exit 69
fi

# Silksong uses the logged-in Steam account ID as the save-directory name.
# Starting the game directly while Steam is closed produces an empty slot list,
# even though the original save remains intact. Bring Steam up first and wait
# for the client to reach Logged On before loading BepInEx.
if ! steam_running || ! steam_logged_on; then
    write_status "$(ss_text "正在启动 Steam 并等待账号登录…" \
                           "Starting Steam and waiting for account sign-in…")"
    if ! /usr/bin/open -a Steam; then
        write_status "$(ss_text \
            "无法启动 Steam。请先手动打开并登录 Steam，然后重试。" \
            "Steam could not be opened. Open it manually, sign in, and try again.")" >&2
        exit 70
    fi
fi

waited=0
while [ "$waited" -lt 45 ]; do
    if steam_running && steam_logged_on; then
        break
    fi
    sleep 1
    waited=$((waited + 1))
done

if ! steam_running || ! steam_logged_on; then
    write_status "$(ss_text \
        "Steam 在 45 秒内没有完成账号登录。请在 Steam 窗口完成登录，再点击对应的模式启动按钮。" \
        "Steam did not finish signing in within 45 seconds. Complete sign-in in Steam, then click the matching launch button again.")" >&2
    exit 70
fi

case "$MODE" in
    flight) MODE_NAME="$(ss_text "独立飞行模式" "standalone flight mode")" ;;
    damage) MODE_NAME="$(ss_text "独立攻击增强模式" "standalone damage boost mode")" ;;
    boss) MODE_NAME="$(ss_text "独立 Boss 训练模式" "standalone Boss practice mode")" ;;
    *) write_status "$(ss_text "未知的运行模式：$MODE" "Unknown runtime mode: $MODE")" >&2; exit 64 ;;
esac
if [ "${SILKSONG_TRAINER_LANGUAGE:-zh-Hans}" = "en" ]; then
    write_status "Steam account ready; starting ${MODE_NAME}…"
else
    write_status "Steam 账号已就绪，正在启动${MODE_NAME}…"
fi
sleep 2

cd "$GAME_ROOT"
if [ "$MACHINE_ARCH" = "arm64" ]; then
    /usr/bin/arch -x86_64 /bin/sh "$GAME_ROOT/run_bepinex.sh" "$@"
    exit $?
fi
/bin/sh "$GAME_ROOT/run_bepinex.sh" "$@"
