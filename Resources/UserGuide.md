# Silksong Toolkit for macOS

Silksong Toolkit is an unofficial, Universal 2 macOS utility for local single-player saves and personal practice. It supports both Apple silicon and Intel Macs. Save fields, scenes, and Boss mappings are verified against game version `1.0.30000`.

This project is not affiliated with, authorized, sponsored, or endorsed by Team Cherry, Hollow Knight: Silksong, Steam, or their respective rights holders. Back up your saves and use the toolkit at your own risk.

## Requirements

- macOS 13 or later
- The Steam version of Hollow Knight: Silksong
- At least one save created in the game
- Rosetta 2 for runtime enhancements on Apple silicon

## Language

Use the selector in the top-right corner to switch between Simplified Chinese and English. The first launch follows your preferred macOS language, and later launches remember your choice.

Switching languages reloads the current save. The app asks for confirmation first because input that has not been written will be replaced by the current save data.

## Basic use

1. Quit Silksong completely.
2. Open `丝之歌修改器.app`. Because the public build is ad-hoc signed and not notarized, you may need to Control-click it in Finder, choose **Open**, and confirm.
3. Choose a save at the top. If no save is detected, click **Choose Save File…** and select `user1.dat`, `user2.dat`, or another slot.
4. Use the four tabs:
   - **Resources & Exploration** — common values, damage multiplier, materials, abilities, maps, and safe teleport.
   - **Boss Practice** — Boss previews, standalone direct fights, and safe-bench navigation.
   - **Runtime Enhancements** — game location, damage-boost launch, and flight-mode launch.
   - **Advanced** — the complete save JSON.
5. Presets update the editor first. Click **Write Changes** to create a backup, write the save, and verify it by reading it back.

Backups are stored in `SilksongTrainerBackups` beside the original save.

## Save editing

The toolkit can edit Rosaries, Shell Shards, current/maximum health, current/maximum Silk, five common materials, and a 1–100 damage multiplier. It can also unlock:

- all seven movement abilities and optionally all six Silk Skills;
- permanent tools and their base ammunition;
- all crests and all crest slots;
- all 28 area maps, the quill, and optionally all pin and marker categories;
- 31 verified safe teleport destinations.

Maximum health values above 99 are experimental. The game HUD was not designed for hundreds of masks and may overlap or animate incorrectly.

Safe teleport only changes the next respawn scene and verified `RestBench` marker. It does not complete quests, change acts, or fabricate story progress.

## Boss Practice

The Boss Practice tab lists 47 encounters across all three acts. Act labels are only menu categories; they do not restrict the selected save.

- Forty-five encounters support direct standalone fights without story, quest, or defeat prerequisites.
- The Summoned Saviour and Plasmified Zango currently provide safe-bench navigation only.
- After a win or death, a next-fight menu opens automatically so another Boss can be selected without restarting the game.
- Press `F7` to hide or reopen the continuous-practice menu.
- Practice blocks save writes and restores the pre-fight scene and character state after each fight.

The first direct fight downloads Pantheon of Pharloom 1.3.2 from Thunderstore and verifies fixed SHA-256 hashes before loading it.

## Flight and damage boost

Runtime modes are isolated:

- **Launch in Flight Mode** loads only the flight plugin.
- **Launch with Damage Boost** loads only the damage plugin.
- Boss Practice loads only the Boss runtime.
- A normal Steam launch remains unmodified.

Flight controls:

- Keyboard: press `F6` to toggle, move with the arrow keys or `WASD`, and hold Dash to accelerate.
- Controller: hold Up + Jump for 2 seconds to enable; hold Jump for 2 seconds to disable.

The damage multiplier affects damage dealt by Hornet’s needle, Silk Skills, and tools. Enemy damage is unchanged. Set the multiplier to `1` and click **Write Changes** to restore original damage.

## Privacy and networking

Save discovery, decryption, editing, backups, and verification happen locally. The toolkit does not upload your save, save JSON, Steam account folder, or progress.

Network access is used only for:

- Boss thumbnails from the Hollow Knight Wiki;
- the fixed-version, hash-verified Boss practice runtime from Thunderstore;
- fixed-version build dependencies when building from source.

For complete technical details, third-party notices, source references, and build instructions, see the project’s [main README](../README.md).
