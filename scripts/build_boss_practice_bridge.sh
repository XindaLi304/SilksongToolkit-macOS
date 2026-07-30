#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
DOTNET="$ROOT_DIR/.build/dotnet/dotnet"
BEPINEX_CORE="$ROOT_DIR/.build/flight-payload/BepInEx/core"
OUTPUT_DIR="$ROOT_DIR/.build/boss-practice-bridge"
export DOTNET_CLI_HOME="$ROOT_DIR/.build/dotnet-home"
export NUGET_PACKAGES="$ROOT_DIR/.build/nuget-packages"
export DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1
export DOTNET_CLI_TELEMETRY_OPTOUT=1

if [[ ! -x "$DOTNET" ]]; then
    echo "缺少便携式 .NET SDK：$DOTNET" >&2
    exit 69
fi

GAME_APP="${SILKSONG_GAME_APP:-}"
if [[ -z "$GAME_APP" ]]; then
    GAME_APP="$(mdfind 'kMDItemFSName == "Hollow Knight Silksong.app"c' | head -n 1)"
fi
if [[ -z "$GAME_APP" ]]; then
    DEFAULT_GAME_APP="$HOME/Library/Application Support/Steam/steamapps/common/Hollow Knight Silksong/Hollow Knight Silksong.app"
    if [[ -d "$DEFAULT_GAME_APP" ]]; then
        GAME_APP="$DEFAULT_GAME_APP"
    fi
fi
GAME_MANAGED="$GAME_APP/Contents/Resources/Data/Managed"
if [[ ! -f "$GAME_MANAGED/UnityEngine.CoreModule.dll" ]]; then
    echo "找不到游戏托管程序集。可设置 SILKSONG_GAME_APP 后重试。" >&2
    exit 66
fi
if [[ ! -f "$BEPINEX_CORE/BepInEx.dll" ]]; then
    echo "缺少 BepInEx 构建引用，请先运行 fetch_flight_assets.sh。" >&2
    exit 69
fi

CSC_CANDIDATES=("$ROOT_DIR"/.build/dotnet/sdk/*/Roslyn/bincore/csc.dll(N))
CSC="${CSC_CANDIDATES[-1]:-}"
BRIDGE_DLL="$OUTPUT_DIR/SilksongTrainerBossPractice.dll"
if [[ ! -f "$CSC" ]]; then
    echo "便携式 .NET SDK 缺少 Roslyn 编译器：$CSC" >&2
    exit 69
fi
mkdir -p "$OUTPUT_DIR"

"$DOTNET" "$CSC" \
    -nologo \
    -noconfig \
    -nostdlib+ \
    -target:library \
    -optimize+ \
    -deterministic+ \
    -warnaserror+ \
    -langversion:7.3 \
    -out:"$BRIDGE_DLL" \
    -reference:"$GAME_MANAGED/mscorlib.dll" \
    -reference:"$GAME_MANAGED/netstandard.dll" \
    -reference:"$GAME_MANAGED/System.dll" \
    -reference:"$GAME_MANAGED/System.Core.dll" \
    -reference:"$BEPINEX_CORE/BepInEx.dll" \
    -reference:"$GAME_MANAGED/UnityEngine.dll" \
    -reference:"$GAME_MANAGED/UnityEngine.CoreModule.dll" \
    -reference:"$GAME_MANAGED/UnityEngine.IMGUIModule.dll" \
    -reference:"$GAME_MANAGED/UnityEngine.InputLegacyModule.dll" \
    "$ROOT_DIR/Sources/BossPracticeBridge/BossPracticeBridge.cs"

test -f "$BRIDGE_DLL"
echo "$BRIDGE_DLL"
