#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
"$ROOT_DIR/scripts/build_app.sh"
"$ROOT_DIR/dist/SilksongTrainerCLI" selftest
"$ROOT_DIR/dist/SilksongTrainerCLI" discover
BOSS_LIST="$("$ROOT_DIR/dist/SilksongTrainerCLI" listbosses)"
test "$(printf '%s\n' "$BOSS_LIST" | wc -l | tr -d ' ')" -ge 45
test "$(printf '%s\n' "$BOSS_LIST" | grep -c '独立直达：')" -eq 45
test "$(printf '%s\n' "$BOSS_LIST" | grep -c '仅导航')" -eq 2
printf '%s\n' "$BOSS_LIST" | grep -q '^bell_beast'
printf '%s\n' "$BOSS_LIST" | grep -q '^grand_mother_silk'
printf '%s\n' "$BOSS_LIST" | grep -q '^watcher_edge'
/usr/bin/lipo "$ROOT_DIR/dist/丝之歌修改器.app/Contents/MacOS/SilksongTrainerApp" \
    -verify_arch arm64 x86_64
/usr/bin/lipo "$ROOT_DIR/dist/SilksongTrainerCLI" -verify_arch arm64 x86_64
/bin/sh -n "$ROOT_DIR/scripts/launch_flight_game.sh"
/bin/sh -n "$ROOT_DIR/scripts/install_boss_practice_mod.sh"
/bin/sh -n "$ROOT_DIR/scripts/runtime_plugin_mode.sh"
/bin/sh -n "$ROOT_DIR/scripts/install_flight_mod.sh"
/bin/sh -n "$ROOT_DIR/scripts/uninstall_flight_mod.sh"
/bin/sh -n "$ROOT_DIR/scripts/install_damage_mod.sh"
/bin/sh -n "$ROOT_DIR/scripts/uninstall_damage_mod.sh"
test -f "$ROOT_DIR/dist/丝之歌修改器.app/Contents/Resources/使用说明.md"
test -f "$ROOT_DIR/dist/丝之歌修改器.app/Contents/Resources/UserGuide.md"
test -f "$ROOT_DIR/dist/丝之歌修改器.app/Contents/Resources/首次使用.txt"
strings "$ROOT_DIR/dist/丝之歌修改器.app/Contents/MacOS/SilksongTrainerApp" | \
    grep 'Silksong Toolkit' >/dev/null
strings "$ROOT_DIR/dist/丝之歌修改器.app/Contents/MacOS/SilksongTrainerApp" | \
    grep 'Resources & Exploration' >/dev/null

FLIGHT_PAYLOAD="$ROOT_DIR/dist/丝之歌修改器.app/Contents/Resources/FlightPayload"
FLIGHT_TOOLS="$ROOT_DIR/dist/丝之歌修改器.app/Contents/Resources/FlightTools"
BOSS_BRIDGE="$ROOT_DIR/dist/丝之歌修改器.app/Contents/Resources/BossPracticePayload/SilksongTrainerBossPractice.dll"
FLIGHT_TEST_ROOT="$ROOT_DIR/.build/native/flight-install-test"
rm -rf "$FLIGHT_TEST_ROOT"
mkdir -p "$FLIGHT_TEST_ROOT/Hollow Knight Silksong.app"
test -f "$FLIGHT_PAYLOAD/BepInEx/core/BepInEx.dll"
test -f "$FLIGHT_PAYLOAD/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"
test -f "$FLIGHT_PAYLOAD/BepInEx/plugins/SilksongTrainerFlight/BepInExUtils.dll"
test -f "$FLIGHT_PAYLOAD/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"
test -s "$BOSS_BRIDGE"
strings "$BOSS_BRIDGE" | grep -q '^1.2.0$'
strings "$BOSS_BRIDGE" | grep -q '^OnGUI$'
strings "$BOSS_BRIDGE" | grep -q '^MonitorContinuousSession$'
strings "$BOSS_BRIDGE" | grep -q '^HandlePickerNavigation$'
"$FLIGHT_TOOLS/install_flight_mod.sh" "$FLIGHT_TEST_ROOT" "$FLIGHT_PAYLOAD"
ENGLISH_INSTALL_OUTPUT="$(SILKSONG_TRAINER_LANGUAGE=en \
    "$FLIGHT_TOOLS/install_flight_mod.sh" "$FLIGHT_TEST_ROOT" "$FLIGHT_PAYLOAD")"
printf '%s\n' "$ENGLISH_INSTALL_OUTPUT" | grep -q 'Flight module installed'
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"
grep -q '^QuickToggleNoClipWaitTime = 2$' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
grep -q '^QuickToggleNoClip = true$' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
grep -q '^NoClipToggleKey = F6$' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
# Reinstall must update an existing config without replacing unrelated choices.
sed -i '' -E 's/^QuickToggleNoClipWaitTime[[:space:]]*=.*/QuickToggleNoClipWaitTime = 1/' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
sed -i '' -E 's/^QuickToggleNoClip[[:space:]]*=.*/QuickToggleNoClip = false/' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
printf '\nTrainerPreserveTest = yes\n' >> \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
"$FLIGHT_TOOLS/install_flight_mod.sh" "$FLIGHT_TEST_ROOT" "$FLIGHT_PAYLOAD"
grep -q '^QuickToggleNoClipWaitTime = 2$' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
grep -q '^QuickToggleNoClip = true$' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
grep -q '^TrainerPreserveTest = yes$' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
grep -q '^NoClipToggleKey = F6$' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/io.github.ykysnk.HKS-NoClip.cfg"
"$FLIGHT_TOOLS/install_damage_mod.sh" "$FLIGHT_TEST_ROOT" "$FLIGHT_PAYLOAD" "3.5"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"
grep -q "PlayerDamageMultiplier = 3.5" \
    "$FLIGHT_TEST_ROOT/BepInEx/config/stebars.silksong.double-damage.cfg"
mkdir -p "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerBossPractice"
touch "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerBossPractice/PantheonOfPharloom.dll"
touch "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerBossPractice/SilksongTrainerBossPractice.dll"

# Each launch mode must load only its own trainer plugin, then restore the
# installed modules when the game exits.
"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" flight prepare
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/BepInExUtils.dll"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll.silksongtrainer-disabled"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerBossPractice/PantheonOfPharloom.dll.silksongtrainer-disabled"
"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" flight restore
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerBossPractice/PantheonOfPharloom.dll"

"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" damage prepare
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll.silksongtrainer-disabled"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerBossPractice/SilksongTrainerBossPractice.dll.silksongtrainer-disabled"
"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" damage restore
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"

"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" boss prepare
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerBossPractice/PantheonOfPharloom.dll"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll.silksongtrainer-disabled"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll.silksongtrainer-disabled"
"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" boss restore
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"
test -f "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"

# Uninstallers also clean files temporarily disabled by another launch mode.
"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" damage prepare
"$FLIGHT_TOOLS/uninstall_flight_mod.sh" "$FLIGHT_TEST_ROOT"
"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" damage restore
test ! -e "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"
test ! -e "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll.silksongtrainer-disabled"
test -f "$FLIGHT_TEST_ROOT/BepInEx/core/BepInEx.dll"

"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" boss prepare
"$FLIGHT_TOOLS/uninstall_damage_mod.sh" "$FLIGHT_TEST_ROOT"
"$FLIGHT_TOOLS/runtime_plugin_mode.sh" "$FLIGHT_TEST_ROOT" boss restore
test ! -e "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"
test ! -e "$FLIGHT_TEST_ROOT/BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll.silksongtrainer-disabled"
test -f "$FLIGHT_TEST_ROOT/BepInEx/config/stebars.silksong.double-damage.cfg"
grep -q '^PlayerDamageMultiplier = 1$' \
    "$FLIGHT_TEST_ROOT/BepInEx/config/stebars.silksong.double-damage.cfg"

SAVE_PATH="$($ROOT_DIR/dist/SilksongTrainerCLI discover | awk 'NR == 1 {sub(/^[^\t]*\t/, ""); print; exit}')"
if [[ -n "$SAVE_PATH" ]]; then
    "$ROOT_DIR/dist/SilksongTrainerCLI" inspect "$SAVE_PATH"
    "$ROOT_DIR/dist/SilksongTrainerCLI" roundtrip "$SAVE_PATH" "$ROOT_DIR/.build/native/user-roundtrip.dat"
    "$ROOT_DIR/dist/SilksongTrainerCLI" verify "$ROOT_DIR/.build/native/user-roundtrip.dat"
    "$ROOT_DIR/dist/SilksongTrainerCLI" storetest "$SAVE_PATH" "$ROOT_DIR/.build/native"
    "$ROOT_DIR/dist/SilksongTrainerCLI" set "$SAVE_PATH" "$ROOT_DIR/.build/native/user-modified.dat" \
        --geo 4321 --shards 888 --max-health 999 --health 999 --max-silk 12 --silk 12
    "$ROOT_DIR/dist/SilksongTrainerCLI" inspect "$ROOT_DIR/.build/native/user-modified.dat"
    "$ROOT_DIR/dist/SilksongTrainerCLI" unlockmap "$SAVE_PATH" "$ROOT_DIR/.build/native/user-map-unlocked.dat" --with-markers
    "$ROOT_DIR/dist/SilksongTrainerCLI" verify "$ROOT_DIR/.build/native/user-map-unlocked.dat"
    "$ROOT_DIR/dist/SilksongTrainerCLI" teleport "$SAVE_PATH" \
        "$ROOT_DIR/.build/native/user-safe-teleport.dat" song_enclave
    "$ROOT_DIR/dist/SilksongTrainerCLI" dumpjson "$ROOT_DIR/.build/native/user-safe-teleport.dat" | \
        jq -e '.playerData.respawnScene == "Song_Enclave" and
               .playerData.respawnMarkerName == "RestBench" and
               .playerData.respawnType == 1 and
               .playerData.mapZone == 6 and
               .playerData.extraRestZone == 11 and
               .playerData.atBench == true' >/dev/null
    "$ROOT_DIR/dist/SilksongTrainerCLI" unlockabilities "$SAVE_PATH" \
        "$ROOT_DIR/.build/native/user-abilities.dat" --with-silk-skills
    "$ROOT_DIR/dist/SilksongTrainerCLI" dumpjson "$ROOT_DIR/.build/native/user-abilities.dat" | \
        jq -e '.playerData.hasDash == true and
               .playerData.hasBrolly == true and
               .playerData.hasWalljump == true and
               .playerData.hasNeedolin == true and
               .playerData.hasHarpoonDash == true and
               .playerData.hasDoubleJump == true and
               .playerData.hasSuperJump == true and
               .playerData.hasNeedleThrow == true and
               .playerData.hasThreadSphere == true and
               .playerData.hasParry == true and
               .playerData.hasSilkCharge == true and
               .playerData.hasSilkBomb == true and
               .playerData.hasSilkBossNeedle == true and
               ([.playerData.Tools.savedData[] |
                 select(.Name == "Silk Boss Needle") | .Data.IsUnlocked][0] == true)' >/dev/null
    "$ROOT_DIR/dist/SilksongTrainerCLI" setmaterials "$SAVE_PATH" \
        "$ROOT_DIR/.build/native/user-materials.dat" \
        --tool-metal 99 --materium 88 --pale-oil 7 --great-shard 10 --common-spine 66
    "$ROOT_DIR/dist/SilksongTrainerCLI" dumpjson "$ROOT_DIR/.build/native/user-materials.dat" | \
        jq -e '([.playerData.Collectables.savedData[] |
                   select(.Name == "Tool Metal") | .Data.Amount][0] == 99) and
               ([.playerData.Collectables.savedData[] |
                   select(.Name == "Materium") | .Data.Amount][0] == 88) and
               ([.playerData.Collectables.savedData[] |
                   select(.Name == "Pale_Oil") | .Data.Amount][0] == 7) and
               ([.playerData.Collectables.savedData[] |
                   select(.Name == "Great Shard") | .Data.Amount][0] == 10) and
               ([.playerData.Collectables.savedData[] |
                   select(.Name == "Common Spine") | .Data.Amount][0] == 66) and
               .playerData.CollectedToolMetal == true and
               .playerData.CollectedCommonSpine == true and
               .playerData.HasSeenShellShards == true' >/dev/null
    "$ROOT_DIR/dist/SilksongTrainerCLI" unlocktools "$SAVE_PATH" \
        "$ROOT_DIR/.build/native/user-tools.dat"
    "$ROOT_DIR/dist/SilksongTrainerCLI" dumpjson "$ROOT_DIR/.build/native/user-tools.dat" | \
        jq -e '([.playerData.Tools.savedData[] |
                   select(.Name == "Straight Pin") |
                   (.Data.IsUnlocked == true and .Data.IsHidden == false and .Data.AmountLeft >= 12)][0] == true) and
               ([.playerData.Tools.savedData[] |
                   select(.Name == "Compass") |
                   (.Data.IsUnlocked == true and .Data.IsHidden == false)][0] == true)' >/dev/null
    CURRENT_CREST=$("$ROOT_DIR/dist/SilksongTrainerCLI" dumpjson "$SAVE_PATH" | \
        jq -r '.playerData.CurrentCrestID')
    "$ROOT_DIR/dist/SilksongTrainerCLI" unlockcrests "$SAVE_PATH" \
        "$ROOT_DIR/.build/native/user-crests.dat"
    "$ROOT_DIR/dist/SilksongTrainerCLI" dumpjson "$ROOT_DIR/.build/native/user-crests.dat" | \
        jq -e --arg current "$CURRENT_CREST" '
               .playerData.CurrentCrestID == $current and
               .playerData.UnlockedExtraYellowSlot == true and
               .playerData.UnlockedExtraBlueSlot == true and
               ([.playerData.ToolEquips.savedData[] |
                   select(.Name == "Hunter" or .Name == "Hunter_v2" or
                          .Name == "Hunter_v3" or .Name == "Reaper" or
                          .Name == "Wanderer" or .Name == "Warrior" or
                          .Name == "Witch" or .Name == "Toolmaster" or
                          .Name == "Spell") |
                   (.Data.Slots | all(.IsUnlocked == true))] | all(. == true)) and
               ([.playerData.ToolEquips.savedData[] |
                   select(.Name == "Hunter_v3") |
                   (.Data.IsUnlocked == true and (.Data.Slots | length) == 7)][0] == true) and
               ([.playerData.ToolEquips.savedData[] |
                   select(.Name == "Reaper") |
                   (.Data.IsUnlocked == true and (.Data.Slots | length) == 7)][0] == true) and
               ([.playerData.ToolEquips.savedData[] |
                   select(.Name == "Wanderer") |
                   (.Data.IsUnlocked == true and (.Data.Slots | length) == 7)][0] == true) and
               ([.playerData.ToolEquips.savedData[] |
                   select(.Name == "Warrior") |
                   (.Data.IsUnlocked == true and (.Data.Slots | length) == 5)][0] == true) and
               ([.playerData.ToolEquips.savedData[] |
                   select(.Name == "Witch") |
                   (.Data.IsUnlocked == true and (.Data.Slots | length) == 6)][0] == true) and
               ([.playerData.ToolEquips.savedData[] |
                   select(.Name == "Toolmaster") |
                   (.Data.IsUnlocked == true and (.Data.Slots | length) == 7)][0] == true) and
               ([.playerData.ToolEquips.savedData[] |
                   select(.Name == "Spell") |
                   (.Data.IsUnlocked == true and (.Data.Slots | length) == 5)][0] == true)' >/dev/null
    if "$ROOT_DIR/dist/SilksongTrainerCLI" dumpjson "$SAVE_PATH" | \
        jq -e '.playerData.blackThreadWorld == true and
               .playerData.defeatedCoralKing == false' >/dev/null; then
        "$ROOT_DIR/dist/SilksongTrainerCLI" practiceboss "$SAVE_PATH" \
            "$ROOT_DIR/.build/native/user-boss-practice.dat" khann
        "$ROOT_DIR/dist/SilksongTrainerCLI" dumpjson "$ROOT_DIR/.build/native/user-boss-practice.dat" | \
            jq -e '.playerData.defeatedCoralKing == false and
                   .playerData.respawnScene == "Coral_Tower_01" and
                   .playerData.respawnMarkerName == "RestBench" and
                   .playerData.respawnType == 1 and
                   .playerData.mapZone == 32 and
                   .playerData.extraRestZone == 13 and
                   .playerData.atBench == true' >/dev/null
    fi
fi
