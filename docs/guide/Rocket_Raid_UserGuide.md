---
title: Rocket Raid
subtitle: Classic BBC Micro & Arcade remake for macOS, version 1.3
cover: ../11_micro.png
cover_alt: BBC Micro mode
palette: 3F4A00 7A8F00 F2F6D9
---
A native macOS remake of the Acornsoft BBC Micro classic **Rocket Raid** (itself inspired by the arcade classic *Scramble*), built in Swift with AppKit, Metal, AVFoundation, GameController and CoreHaptics — zero external dependencies.

You fly low through six hostile sectors with a forward laser and gravity bombs, hitting fuel depots to keep your tanks topped up, and destroy the command core at the end of the fortress. Play in authentic **BBC Micro** mode, or switch at any time to **Hi-Res** with `F12`.

# Gallery

| ![Title page](../00_title.png) | ![Metropolis](../05_sector_5.png) |
|---|---|
| ![Title page (BBC Micro)](../10_title_micro.png) | ![Caverns](../04_sector_4.png) |

# The screen

The game is a fixed 4:3 picture (1024 × 768) over a strip of twelve red BBC function keys, in a 1024 × 832 window. Resize the window or go full screen and it keeps its shape, with black bars at the sides if need be.

- **Along the top**: your SCORE, the HIGH score and the SECTOR you are in.
- **Along the bottom**: your spare ships on the left, the progress strip through the six sectors in the middle, and your FUEL on the right.
- **The strip**: press a function key, or click it on the strip. Keys that can't be used at the moment are dimmed; a key that is on is blue.

## Function keys

| Key | What it does |
|---|---|
| F1 | PLAY from the title page; RESUME when paused (blue PLAYING during a game) |
| F2 | PAUSE, and again to carry on |
| F3 | SOUND on / off |
| F4 | MUSIC on / off |
| F5 | HI-SCORES: the full table (title page) |
| F6 | CONTROLS: the keys, mouse and controller (title page) |
| F7 | BRIEFING: the mission and what each target scores (title page) |
| F8 | CONTROL: KEYS, MOUSE or JOYSTICK (title page or paused) |
| F10 | FULLSCRN: full screen on / off |
| F11 | TITLE: leave the raid for the title page |
| F12 | HI-RES on / off; off is the BBC Micro picture |

## The title page and its pages

The title page shows the logo, PRESS SPACE OR F1 TO PLAY and the top three pilots. Press Space, Return or F1 to play; a mouse click never starts the game. F5, F6 and F7 open the High Scores, Controls and Briefing pages; Esc (or the same key again) closes them.

| ![High scores (F5)](../07_high_scores.png) | ![Briefing (F7)](../09_briefing.png) |
|---|---|

## Pausing

Press F2, Esc or P (Options or Menu on a controller) to pause. The game stops under a plain PAUSED screen: F2 or Esc carries on, F11 goes back to the title page, and F8 changes the controls.

# Features
- **Six sectors**, then a faster, more aggressive second loop:

| Sector | Hazard |
|---|---|
| **Highlands** | Ground rockets that launch as you pass |
| **Drone Field** | Packs of interceptor drones, some of them homing |
| **Meteor Belt** | Indestructible meteors streaking in low |
| **Caverns** | A ceiling that closes in, with stalactites |
| **Metropolis** | Thread the towers; targets sit on the rooftops |
| **Fortress** | Armoured ceilings and bastions, then the command core. Miss it and you go round again |
- **Rules**: fuel burns constantly and depots refill it. Rockets score 50 on the ground and 80 in the air, depots 150, drones 100, and radar beacons 100–300. Extra ship every 10,000. A sector progress strip runs along the bottom of the picture.
- **Renderer** (Metal, everything drawn in code):
  - Distance-field terrain with strata, topsoil, cratered regolith, lit tower blocks and riveted fortress plate, each outlined in its sector's glowing primary colour.
  - Dynamic lights with soft shadows from the engine, rocket exhaust, meteors, laser bolts and explosions.
  - Parallax mountain ranges and a city skyline, a lit moon, stars and cavern back-walls.
  - HDR bloom with ACES tone mapping.
  - Two displays (F12): **Hi-Res** and **BBC Micro** (crisp 1982 BBC Micro 8-bit pixel art).
- **Art**: high-resolution Core Graphics vector art (`Art.swift`) for **Hi-Res**, paired with authentic 1982 BBC Micro pixel-art sprites (`RetroArt.swift`) for **BBC Micro**, plus a custom volcanic-cavern app icon (`IconRenderer.swift`).
- **Sound**: a warm real-time chip synthesiser (triangle, sine, and warm-saw oscillators with LFSR noise, filtering, and reverb). It plays laser zaps, whistling bombs, rocket launches, explosions, low-fuel warnings, a heroic F-Mixolydian synth-rock title theme, softened retro SFX, and jingles.
- **High scores**: top 8 with initials, saved to `~/Library/Application Support/Rocket Raid/highscores.json`.

\pagebreak

# Controls

## Choosing keys, mouse or joystick (F8)

The keyboard always works. F8 chooses what else flies the ship: **KEYS** (keyboard only, the default), **MOUSE** (the ship follows the pointer) or **JOYSTICK** (a game controller). Change it on the title page or when paused; the game remembers your choice next time. The mouse and the controller are ignored unless chosen, and the mouse pointer always stays visible.

| Action | Keyboard | Mouse / trackpad | DualSense | Xbox |
|---|---|---|---|---|
| Start | Space, Return or F1 |  |  |  |
| Fly | ← → ↑ ↓ or W A S D | The ship follows the pointer | Left stick or D-pad | Left stick or D-pad |
| Fire laser | Space, Return, J or Ctrl | Click and hold | R2, ✕ or R1 | RT, A or RB |
| Drop bomb | Shift, Z, X, B or K | Right click / two-finger click / Force Click | L2, □, L1 or ○ | LT, X, LB or B |
| Pause | F2, Esc or P |  | Options | Menu |

M, G and F still work as shortcuts for sound, Hi-Res and full screen (also ⌃⌘F).

On a DualSense, R2 has a gun-trigger break and the light bar shows your fuel. Both DualSense and Xbox controllers get impact haptics. Analogue thumbsticks use a progressive non-linear response curve with a small radial deadzone and extra-gentle vertical precision near centre, ramping smoothly to full speed at full deflection. Pair either over Bluetooth in System Settings before launching.

# Installing a release
1. Download Rocket-Raid-v1.3-macOS-arm64.dmg (or the .zip) from the [Releases](https://github.com/Redbreva/Rocket-Raid/releases) page. It needs a Mac with Apple silicon and macOS 14 or later.
2. Open the disk image and drag **Rocket Raid** into **Applications**.
3. The app is ad-hoc signed, not notarised, so macOS blocks it the first time. Try to open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**. Or run xattr -dr com.apple.quarantine "/Applications/Rocket Raid.app" in Terminal.

\pagebreak

# Building and running

Everything builds outside iCloud Drive, in `~/Developer/Builds/Rocket-Raid` (`ROCKET_RAID_BUILD_DIR` to change it).

Needs macOS 14 or later and Xcode (Swift 5.10+).

```
./bundle_app.sh
open ~/Developer/Builds/Rocket-Raid/"Rocket Raid.app"
```

Run the tests (course layout, passable corridor, object placement, scoring, fuel, mission completion, progressive stick curve):

```
./run_tests.sh
```

Render the screenshot set without opening a window:

```
~/Developer/Builds/Rocket-Raid/.build/release/RocketRaidApp --snapshot ~/Developer/Builds/Rocket-Raid/snapshots
```

Make release packages (DMG, zip, checksums in `~/Developer/Builds/Rocket-Raid/dist/`):

```
./package_release.sh 1.3
```

# Layout

| Path | What |
|---|---|
| `Sources/RocketRaidCore/Course.swift` | Seeded sector generation (terrain, ceilings, city blocks, fortress), distance field |
| `Sources/RocketRaidCore/Game.swift` | Ship, weapons, enemies, fuel, scoring and sector flow |
| `Sources/RocketRaidApp/Renderer.swift`, `Shaders.swift` | Metal pipeline and shaders |
| `Sources/RocketRaidApp/Art.swift`, `RetroArt.swift`, `Atlas.swift`, `IconRenderer.swift` | Vector & BBC Micro sprite art, glyphs, app icon |
| `Sources/RocketRaidApp/GameScene.swift`, `Effects.swift`, `Batch.swift` | Screens, camera, HUD, particles |
| `Sources/RocketRaidApp/BBCFrame.swift` | The 4:3 picture and the function-key strip |
| `Sources/RocketRaidApp/Audio.swift` | Chip synthesiser and music |
| `Sources/RocketRaidApp/Input.swift`, `main.swift` | Keyboard, mouse, trackpad, controllers, window |

\pagebreak

# History

- **v1.3** — The BBC frame: a 4:3 picture over a strip of twelve BBC function keys, a score line along the top, a new title page with High Scores / Controls / Briefing pages, a plain pause screen, and F8 to choose keys, mouse or joystick. Arcade CRT removed (F12 toggles Hi-Res / BBC Micro); solid page backgrounds; refreshed User Guide and screenshots.
- **v1.2** — Authentic 1982 BBC Micro 8-bit pixel-art sprites and rebuilt Arcade CRT mode; warm F-Mixolydian synth-rock chip music and softened SFX; progressive non-linear joystick curve with finer vertical control; redesigned volcanic-cavern app icon; refreshed User Guide and screenshots.
- **v1.1** — Renamed from Sortie to Rocket Raid, refined HUD and sector flow, and added the illustrated PDF User Guide generator.
- **v1.0** — Initial release (as Sortie).
