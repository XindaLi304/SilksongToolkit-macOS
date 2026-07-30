#!/bin/sh
set -eu

ss_msg() {
    if [ "${SILKSONG_TRAINER_LANGUAGE:-zh-Hans}" = "en" ]; then
        printf '%s\n' "$2"
    else
        printf '%s\n' "$1"
    fi
}

if [ "$#" -ne 5 ]; then
    ss_msg "用法：install_boss_practice_mod.sh GAME_ROOT LOADER_PAYLOAD BRIDGE_DLL BOSS_NAME SAVE_SLOT" \
           "Usage: install_boss_practice_mod.sh GAME_ROOT LOADER_PAYLOAD BRIDGE_DLL BOSS_NAME SAVE_SLOT" >&2
    exit 64
fi

GAME_ROOT="$1"
PAYLOAD_ROOT="$2"
BRIDGE_DLL="$3"
BOSS_NAME="$4"
SAVE_SLOT="$5"
GAME_APP="$GAME_ROOT/Hollow Knight Silksong.app"
PLUGIN_DIR="$GAME_ROOT/BepInEx/plugins/SilksongTrainerBossPractice"
CONFIG_DIR="$GAME_ROOT/BepInEx/config"
CACHE_DIR="$GAME_ROOT/BepInEx/cache/SilksongTrainer"
ARCHIVE="$CACHE_DIR/Pantheon_Of_Pharloom-1.3.2.zip"
DOWNLOAD="$ARCHIVE.download"
EXTRACT_DIR="$CACHE_DIR/Pantheon_Of_Pharloom-1.3.2"
PANTHEON_DLL="$EXTRACT_DIR/PantheonOfPharloom.dll"
REQUEST="$CONFIG_DIR/local.xindali.silksongtrainer.boss-practice.request"
STATUS="$CONFIG_DIR/local.xindali.silksongtrainer.boss-practice.status"
ARCHIVE_SHA256="7f6daa1eecaab888c24e687406b7a9dc90aef1c1fbff5828321fd6b49e040097"
DLL_SHA256="8a733af111d4d7cab0589ad5ab54b1d5e2e97290f6e148fb16c84f288f98bb53"
DOWNLOAD_URL="https://thunderstore.io/package/download/momochi003/Pantheon_Of_Pharloom/1.3.2/"

if [ ! -d "$GAME_APP" ]; then
    ss_msg "找不到游戏：$GAME_APP" "Game not found: $GAME_APP" >&2
    exit 66
fi
if [ ! -f "$PAYLOAD_ROOT/BepInEx/core/BepInEx.dll" ] || [ ! -f "$BRIDGE_DLL" ]; then
    ss_msg "应用内的 Boss 训练资源不完整，请重新安装修改器。" \
           "The Boss practice resources in the app are incomplete. Reinstall the toolkit." >&2
    exit 69
fi
case "$SAVE_SLOT" in
    ''|*[!0-9]*)
        ss_msg "存档槽编号无效：$SAVE_SLOT" "Invalid save slot number: $SAVE_SLOT" >&2
        exit 65
        ;;
esac

if [ ! -f "$GAME_ROOT/BepInEx/core/BepInEx.dll" ]; then
    /usr/bin/ditto "$PAYLOAD_ROOT/BepInEx/core" "$GAME_ROOT/BepInEx/core"
    /usr/bin/ditto "$PAYLOAD_ROOT/BepInEx/config" "$CONFIG_DIR"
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

mkdir -p "$PLUGIN_DIR" "$CONFIG_DIR" "$CACHE_DIR" "$EXTRACT_DIR"

archive_hash=""
if [ -f "$ARCHIVE" ]; then
    archive_hash="$(shasum -a 256 "$ARCHIVE" | awk '{print $1}')"
fi
if [ "$archive_hash" != "$ARCHIVE_SHA256" ]; then
    /usr/bin/curl -L --retry 3 --fail --silent --show-error \
        "$DOWNLOAD_URL" -o "$DOWNLOAD"
    archive_hash="$(shasum -a 256 "$DOWNLOAD" | awk '{print $1}')"
    if [ "$archive_hash" != "$ARCHIVE_SHA256" ]; then
        ss_msg "Boss 训练模块下载校验失败；未安装任何未经验证的文件。" \
               "Boss practice module download verification failed; no unverified file was installed." >&2
        exit 65
    fi
    mv -f "$DOWNLOAD" "$ARCHIVE"
fi

/usr/bin/unzip -oq "$ARCHIVE" PantheonOfPharloom.dll -d "$EXTRACT_DIR"
dll_hash="$(shasum -a 256 "$PANTHEON_DLL" | awk '{print $1}')"
if [ "$dll_hash" != "$DLL_SHA256" ]; then
    ss_msg "PantheonOfPharloom.dll 校验失败；未载入该文件。" \
           "PantheonOfPharloom.dll verification failed; the file was not loaded." >&2
    exit 65
fi

cp "$PANTHEON_DLL" "$PLUGIN_DIR/PantheonOfPharloom.dll"
cp "$BRIDGE_DLL" "$PLUGIN_DIR/SilksongTrainerBossPractice.dll"
rm -f "$PLUGIN_DIR/PantheonOfPharloom.dll.silksongtrainer-disabled" \
      "$PLUGIN_DIR/SilksongTrainerBossPractice.dll.silksongtrainer-disabled"

# Pantheon uses B for its own menu. Move an already-installed flight toggle to
# F6 so a later enhanced launch cannot activate both features at once.
NOCLIP_CONFIG="$CONFIG_DIR/io.github.ykysnk.HKS-NoClip.cfg"
if [ -f "$GAME_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll" ] && \
   [ -f "$NOCLIP_CONFIG" ]; then
    if grep -q '^NoClipToggleKey[[:space:]]*=' "$NOCLIP_CONFIG"; then
        /usr/bin/sed -i '' -E \
            's/^NoClipToggleKey[[:space:]]*=.*/NoClipToggleKey = F6/' \
            "$NOCLIP_CONFIG"
    else
        printf '\nNoClipToggleKey = F6\n' >> "$NOCLIP_CONFIG"
    fi
fi

request_id="$(date +%s)-$$"
printf '%s\n' \
    'version=1' \
    "request_id=$request_id" \
    "boss=$BOSS_NAME" \
    "slot=$SAVE_SLOT" \
    "language=${SILKSONG_TRAINER_LANGUAGE:-zh-Hans}" \
    > "$REQUEST"
if [ "${SILKSONG_TRAINER_LANGUAGE:-zh-Hans}" = "en" ]; then
    STATUS_MESSAGE="Standalone practice module ready: $BOSS_NAME"
else
    STATUS_MESSAGE="独立训练模块已就绪：$BOSS_NAME"
fi
printf '%s\n' \
    'state=installed' \
    "message=$STATUS_MESSAGE" \
    > "$STATUS"
printf '%s\n' \
    'owner=SilksongTrainer' \
    'bridge=SilksongTrainerBossPractice-1.2.0' \
    'runtime=Pantheon_Of_Pharloom-1.3.2' \
    "source=$DOWNLOAD_URL" \
    > "$GAME_ROOT/.silksong_trainer_boss_practice"

test -f "$PLUGIN_DIR/PantheonOfPharloom.dll"
test -f "$PLUGIN_DIR/SilksongTrainerBossPractice.dll"
ss_msg "独立 Boss 训练已准备：${BOSS_NAME}。正在启动游戏并自动载入存档。" \
       "Standalone Boss practice is ready for ${BOSS_NAME}. Launching the game and loading the save automatically."
