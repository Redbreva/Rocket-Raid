# Rocket Raid — v1.1

An original low-level strike shooter for macOS, in the spirit of the side-scrolling 8-bit home-micro shooters
of the early 1980s but built to current standards: Retina Metal rendering with HDR bloom, dynamic lighting,
procedural terrain and cities, particle effects, haptics and full controller support.

The ground scrolls continuously. Fly low through six hostile sectors with a forward laser and gravity bombs.
Bomb or shoot fuel depots to keep your tanks topped up, and destroy the command core at the end of the fortress.

## Gallery

| Title screen | Metropolis |
|---|---|
| ![Title screen](docs/00_title.png) | ![Metropolis](docs/05_sector_5.png) |

## Downloads

| Release | What | Files |
|---|---|---|
| **v1.1** | Current version (this code) | `Rocket-Raid-v1.1-macOS-arm64.dmg`, `Rocket-Raid-v1.1-macOS-arm64.zip` |
| **v1.0** | First release, as Sortie | `Sortie-v1.0-macOS-arm64.dmg`, `Sortie-v1.0-macOS-arm64.zip` |

1. Download `Rocket-Raid-v1.1-macOS-arm64.dmg` (or the `.zip`) from the
   [Releases](https://github.com/Redbreva/Rocket-Raid/releases) page. It needs a Mac with Apple silicon and macOS 14 or later.
2. Open the disk image and drag **Rocket Raid** into **Applications**.
3. The app is ad-hoc signed, not notarised, so macOS blocks it the first time. Try to open it once, then go to
   **System Settings → Privacy & Security** and click **Open Anyway**. Or run
   `xattr -dr com.apple.quarantine "/Applications/Rocket Raid.app"` in Terminal.

## Key Features

- **Six original sectors**, then a faster, more aggressive second loop:

  | Sector | Hazard |
  |---|---|
  | **Highlands** | Ground rockets that launch as you pass |
  | **Drone Field** | Packs of interceptor drones, some of them homing |
  | **Meteor Belt** | Indestructible meteors streaking in low |
  | **Caverns** | A ceiling that closes in, with stalactites |
  | **Metropolis** | Thread the towers; targets sit on the rooftops |
  | **Fortress** | Armoured ceilings and bastions, then the command core. Miss it and you go round again |

- **Rules**: fuel burns constantly and depots refill it. Rockets score 50 on the ground and 80 in the air,
  depots 150, drones 100, and radar beacons 100–300. Extra ship every 10,000. A sector progress strip runs
  across the top.
- **Renderer** (Metal, everything drawn in code):
  - Distance-field terrain with strata, topsoil, cratered regolith, lit tower blocks and riveted fortress plate,
    each outlined in its sector's glowing primary colour.
  - Dynamic lights with soft shadows from the engine, rocket exhaust, meteors, laser bolts and explosions.
  - Parallax mountain ranges and a city skyline, a lit moon, stars and cavern back-walls.
  - HDR bloom with ACES tone mapping.
  - Three display modes (`G`): **Modern HD**, **Arcade CRT** and **8-Colour Micro**.
- **Art**: the strike craft, ground-to-air rockets, launch pads, fuel depots, radar beacons, drones, meteors and
  command core are original vector designs drawn with Core Graphics at high resolution.
- **Sound**: a real-time chip synthesiser (square waves and LFSR noise) with filtering and reverb. It plays
  laser zaps, whistling bombs, rocket launches, explosions, low-fuel warnings, an original title theme and jingles.
- **High scores**: top 8 with initials, saved to `~/Library/Application Support/Rocket Raid/highscores.json`.

## Controls

| Action | Keyboard | Mouse / trackpad | DualSense | Xbox |
|---|---|---|---|---|
| Fly | `←` `→` `↑` `↓` or `W` `A` `S` `D` | The ship follows the pointer | Left stick or D-pad | Left stick or D-pad |
| Fire laser | `Space`, `Return` or `J` | Click and hold | `R2`, `✕` or `R1` | `RT`, `A` or `RB` |
| Drop bomb | `Shift`, `Z`, `X` or `B` | Right click / two-finger click / Force Click | `L2`, `□`, `L1` or `○` | `LT`, `X`, `LB` or `B` |
| Pause | `Esc` or `P` | | Options | Menu |

Also: `M` mute, `G` display mode, `F` (or `⌃⌘F`) full screen.

On a DualSense, `R2` has a gun-trigger break and the light bar shows your fuel. Both DualSense and Xbox
controllers get impact haptics. Pair either over Bluetooth in System Settings before launching.

## User Guide

The illustrated user guide, `Rocket_Raid_UserGuide.pdf`, is packed beside the app in the release downloads (from the next release on).

It is built from `docs/guide/Rocket_Raid_UserGuide.md` by `python3 docs/guide/build_guide.py` (it needs `wordcraft-cli`, and Swift to check the page layout). Edit the Markdown, not the PDF: the PDF is not kept in the repository, and `./package_release.sh` rebuilds it.

## Building & Testing

Everything builds outside iCloud Drive, in `~/Developer/Builds/Rocket-Raid` (`ROCKET_RAID_BUILD_DIR` to change it).

Needs macOS 14 or later and Xcode (Swift 5.10+).

```zsh
./bundle_app.sh
open ~/Developer/Builds/Rocket-Raid/"Rocket Raid.app"
```

Run the tests (course layout, passable corridor, object placement, scoring, fuel, mission completion):

```zsh
./run_tests.sh
```

Render the screenshot set without opening a window:

```zsh
~/Developer/Builds/Rocket-Raid/.build/release/RocketRaidApp --snapshot ~/Developer/Builds/Rocket-Raid/snapshots
```

Make release packages (DMG, zip, checksums in `~/Developer/Builds/Rocket-Raid/dist/`):

```zsh
./package_release.sh 1.1
```

## Project Structure

| Path | What |
|---|---|
| `Sources/RocketRaidCore/Course.swift` | Seeded sector generation (terrain, ceilings, city blocks, fortress), distance field |
| `Sources/RocketRaidCore/Game.swift` | Ship, weapons, enemies, fuel, scoring and sector flow |
| `Sources/RocketRaidApp/Renderer.swift`, `Shaders.swift` | Metal pipeline and shaders |
| `Sources/RocketRaidApp/Art.swift`, `Atlas.swift`, `IconRenderer.swift` | Procedural sprite art, glyphs, app icon |
| `Sources/RocketRaidApp/GameScene.swift`, `Effects.swift`, `Batch.swift` | Screens, camera, HUD, particles |
| `Sources/RocketRaidApp/Audio.swift` | Chip synthesiser and music |
| `Sources/RocketRaidApp/Input.swift`, `main.swift` | Keyboard, mouse, trackpad, controllers, window |
