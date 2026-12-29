# Rocket Raid (for macOS and the web) — v1.8

A remake of the Acornsoft BBC Micro classic **Rocket Raid** (itself inspired by the arcade classic *Scramble*), written in Swift. There are two versions, made from the same source:

- **macOS:** a native Mac app, ready to [download](https://github.com/Redbreva/Rocket-Raid/releases/latest), built to current standards: Retina Metal rendering with HDR bloom, dynamic lighting, procedural terrain and cities, particle effects, haptics, and full controller support.
- **Web:** the same game in a browser, on a Mac, Windows or Linux computer. You build it yourself: see [Web/README.md](Web/README.md).

The ground scrolls continuously. Fly low through six hostile sectors with a forward laser and gravity bombs.
Bomb or shoot fuel depots to keep your tanks topped up, and destroy the command core at the end of the fortress.

## Gallery

| Title page | Metropolis (Hi-Res) |
|---|---|
| ![Title page](docs/00_title.png) | ![Metropolis (Hi-Res)](docs/05_sector_5.png) |
| **Fortress (BBC Micro)** | **Title page (BBC Micro)** |
| ![Fortress (BBC Micro)](docs/11_micro.png) | ![Title page (BBC Micro)](docs/10_title_micro.png) |
| **Briefing (F7)** | **Controls (F6)** |
| ![Briefing (F7)](docs/09_briefing.png) | ![Controls (F6)](docs/08_controls.png) |

## Downloads

| Release | What | Files |
|---|---|---|
| **v1.8** | Engine rumble only with the controller (this code) | `Rocket-Raid-v1.8-macOS-arm64.dmg`, `Rocket-Raid-v1.8-macOS-arm64.zip` |
| **v1.7** | Click to start with the mouse | `Rocket-Raid-v1.7-macOS-arm64.dmg`, `Rocket-Raid-v1.7-macOS-arm64.zip` |
| **v1.6** | Clearer title page and a clean start | `Rocket-Raid-v1.6-macOS-arm64.dmg`, `Rocket-Raid-v1.6-macOS-arm64.zip` |
| **v1.5** | Remembered display | `Rocket-Raid-v1.5-macOS-arm64.dmg`, `Rocket-Raid-v1.5-macOS-arm64.zip` |
| **v1.4** | Controller pause and low-battery warning | `Rocket-Raid-v1.4-macOS-arm64.dmg`, `Rocket-Raid-v1.4-macOS-arm64.zip` |
| **v1.3** | The BBC frame and function-key strip | `Rocket-Raid-v1.3-macOS-arm64.dmg`, `Rocket-Raid-v1.3-macOS-arm64.zip` |
| **v1.2** | Earlier release (BBC Micro art, Arcade CRT) | `Rocket-Raid-v1.2-macOS-arm64.dmg`, `Rocket-Raid-v1.2-macOS-arm64.zip` |
| **v1.1** | Renamed to Rocket Raid | `Rocket-Raid-v1.1-macOS-arm64.dmg`, `Rocket-Raid-v1.1-macOS-arm64.zip` |
| **v1.0** | First release, as Sortie | `Sortie-v1.0-macOS-arm64.dmg`, `Sortie-v1.0-macOS-arm64.zip` |

1. Download `Rocket-Raid-v1.8-macOS-arm64.dmg` (or the `.zip`) from the
   [Releases](https://github.com/Redbreva/Rocket-Raid/releases) page. It needs a Mac with Apple silicon and macOS 14 or later.
2. Open the disk image and drag **Rocket Raid** into **Applications**.
3. The app is ad-hoc signed, not notarised, so macOS blocks it the first time. Try to open it once, then go to
   **System Settings → Privacy & Security** and click **Open Anyway**. Or run
   `xattr -dr com.apple.quarantine "/Applications/Rocket Raid.app"` in Terminal.

## What's New in v1.8

- **No engine rumble with KEYS or MOUSE**: a connected controller kept its faint engine rumble going during a game, whatever was chosen on `F8`. Now you feel it only with JOYSTICK.
- **A web version**: the game can now also be built to play in a browser (see [Web/README.md](Web/README.md)), with the same engine rumble.

## What Was New in v1.7

- **Click to start**: with MOUSE chosen on `F8`, a click on the picture now starts the game, and closes the High scores, Controls and Briefing pages. The title page says so. With KEYS or JOYSTICK, a click still does nothing.

## What Was New in v1.6

- **A clearer title page**: the lettering stands on dark panels, so the scene no longer shows through it.
- **A clean start**: the key or button that starts a game is no longer also taken as your first move or shot in it.

## What Was New in v1.5

- **The game remembers your display**: it now starts in the BBC Micro picture the first time (it always started in Hi-Res), then in whichever you last chose with `F12`.

The game is unchanged.

## What Was New in v1.4

- **Losing the controller pauses the game**, and the pause screen says when it has reconnected. `Space` or `F1` carries on with the keyboard.
- **Low-battery warning** for the controller.
- **A clearer pause screen**, showing which controls are chosen and that `F11` ends the game.
- **A BBC Micro title page**: in the BBC Micro picture, the title is built from blocky character cells in BBC colours.

## What Was New in v1.3

- **The BBC frame**: the game now plays in a fixed 4:3 picture (1024 × 768) over a strip of twelve red BBC function keys, in a 1024 × 832 window that keeps its shape and letterboxes in black when resized or full screen. The side panels, backdrop grid and in-game menus have gone.
- **A score line along the top** (SCORE, HIGH and SECTOR) and your spare ships along the bottom left, beside the sector progress strip and the fuel gauge.
- **The function-key strip**: `F1` Play / Resume, `F2` Pause, `F3` Sound, `F4` Music, `F5` High scores, `F6` Controls, `F7` Briefing, `F8` Control, `F10` Full screen, `F11` Title, `F12` Hi-Res. Press the key or click it on the strip; keys that can't be used are dimmed, and a key that is on is blue.
- **Choose how you play with `F8`**: **KEYS** (the default), **MOUSE** or **JOYSTICK**, remembered between runs and changeable on the title page or when paused. The mouse and the controller only fly the ship when chosen; the keyboard always works.
- **The pointer always stays visible**, and a click never starts the game: `Space`, `Return` or `F1` do.
- **A new title page** (the logo, PRESS SPACE OR F1 TO PLAY and the top three pilots), with **High Scores**, **Controls** and **Briefing** pages on `F5`–`F7`, and a plain **PAUSED** screen.
- **Two displays**: `F12` switches between **Hi-Res** and **BBC Micro**. The Arcade CRT mode has gone.
- **Fixes**: pages and bands have solid backgrounds (big rectangles no longer fade at their edges), and the streaks behind the title logo have gone.

## Key Features

- **Six sectors**, then a faster, more aggressive second loop:

  | Sector | Hazard |
  |---|---|
  | **Highlands** | Ground rockets that launch as you pass |
  | **Drone Field** | Packs of interceptor drones, some of them homing |
  | **Meteor Belt** | Indestructible meteors streaking in low |
  | **Caverns** | A ceiling that closes in, with stalactites |
  | **Metropolis** | Thread the towers; targets sit on the rooftops |
  | **Fortress** | Armoured ceilings and bastions, then the command core. Miss it and you go round again |

- **Rules**: fuel burns constantly and depots refill it. Rockets score 50 on the ground and 80 in the air,
  depots 150, drones 100, and radar beacons 100–300. Extra ship every 10,000. A sector progress strip and the
  fuel gauge run along the bottom of the picture.
- **The BBC frame**: a 4:3 picture over a strip of twelve BBC function keys, with the score line along the top.
  The title page shows the top three scores; `F5` shows the full table, `F6` the controls and `F7` the briefing
  (what each target scores).
- **Renderer** (Metal, everything drawn in code):
  - Distance-field terrain with strata, topsoil, cratered regolith, lit tower blocks and riveted fortress plate,
    each outlined in its sector's glowing primary colour.
  - Dynamic lights with soft shadows from the engine, rocket exhaust, meteors, laser bolts and explosions.
  - Parallax mountain ranges and a city skyline, a lit moon, stars and cavern back-walls.
  - HDR bloom with ACES tone mapping.
  - Two displays (`F12`): **Hi-Res** and **BBC Micro** (crisp 1982 BBC Micro 8-bit pixel art).
- **Art**: high-resolution Core Graphics vector art (`Art.swift`) for **Hi-Res**, paired with authentic 1982 BBC Micro pixel-art sprites (`RetroArt.swift`) for **BBC Micro**, plus a custom volcanic-cavern app icon (`IconRenderer.swift`).
- **Sound**: a warm real-time chip synthesiser (triangle, sine, and warm-saw oscillators with LFSR noise, filtering, and reverb). It plays laser zaps, whistling bombs, rocket launches, explosions, low-fuel warnings, a heroic F-Mixolydian synth-rock title theme, softened retro SFX, and jingles.
- **High scores**: top 8 with initials, saved to `~/Library/Application Support/Rocket Raid/highscores.json`.

## Controls

The keyboard always works. The mouse and a controller only fly the ship when you choose them with `F8` (on the title page or when paused).

| Action | Keyboard | Mouse / trackpad (`F8` MOUSE) | DualSense (`F8` JOYSTICK) | Xbox (`F8` JOYSTICK) |
|---|---|---|---|---|
| Start | `Space`, `Return` or `F1` | Click the picture | | |
| Fly | `←` `→` `↑` `↓` or `W` `A` `S` `D` | The ship follows the pointer | Left stick or D-pad | Left stick or D-pad |
| Fire laser | `Space`, `Return`, `J` or `Ctrl` | Click and hold | `R2`, `✕` or `R1` | `RT`, `A` or `RB` |
| Drop bomb | `Shift`, `Z`, `X`, `B` or `K` | Right click / two-finger click / Force Click | `L2`, `□`, `L1` or `○` | `LT`, `X`, `LB` or `B` |
| Pause | `F2`, `Esc` or `P` | | Options | Menu |

The function keys (press them, or click them on the strip under the picture):

| Key | What it does |
|---|---|
| `F1` | Play from the title page; Resume when paused (blue PLAYING during a game) |
| `F2` | Pause / carry on |
| `F3` | Sound on / off |
| `F4` | Music on / off |
| `F5` | High scores (title page) |
| `F6` | Controls (title page) |
| `F7` | Briefing: the mission and what each target scores (title page) |
| `F8` | Control: KEYS, MOUSE or JOYSTICK (title page or paused; remembered) |
| `F10` | Full screen (also `⌃⌘F`) |
| `F11` | Back to the title page |
| `F12` | Hi-Res on / off (off is the BBC Micro picture) |

Keys that can't be used at the moment are dimmed; a key that is on is blue. `M`, `G` and `F` still work as shortcuts for sound, Hi-Res and full screen.

On a DualSense, `R2` has a gun-trigger break and the light bar shows your fuel. Both DualSense and Xbox
controllers get impact haptics. Analogue thumbsticks use a progressive non-linear response curve with a small radial deadzone and extra-gentle vertical precision near centre, ramping smoothly to full speed at full deflection. Pair either over Bluetooth in System Settings before launching.

## User Guide

The illustrated user guide, `Rocket_Raid_UserGuide.pdf`, is packed beside the app in the release downloads.

It is built from `docs/guide/Rocket_Raid_UserGuide.md` by `python3 docs/guide/build_guide.py` (it needs `wordcraft-cli`, and Swift to check the page layout). Edit the Markdown, not the PDF: the PDF is not kept in the repository, and `./package_release.sh` rebuilds it.

## Building & Testing

Everything builds outside iCloud Drive, in `~/Developer/Builds/Rocket-Raid` (`ROCKET_RAID_BUILD_DIR` to change it).

Needs macOS 14 or later and Xcode (Swift 5.10+).

```zsh
./bundle_app.sh
open ~/Developer/Builds/Rocket-Raid/"Rocket Raid.app"
```

Run the tests (course layout, passable corridor, object placement, scoring, fuel, mission completion, progressive stick curve):

```zsh
./run_tests.sh
```

Render the screenshot set without opening a window:

```zsh
~/Developer/Builds/Rocket-Raid/.build/release/RocketRaidApp --snapshot ~/Developer/Builds/Rocket-Raid/snapshots
```

Make release packages (DMG, zip, checksums in `~/Developer/Builds/Rocket-Raid/dist/`):

```zsh
./package_release.sh 1.8
```

### In a browser

`Web` builds the same game for a web browser, from the same source: see [Web/README.md](Web/README.md). It is not part of the
Mac downloads, and the Mac app doesn't need it.

## Project Structure

| Path | What |
|---|---|
| `Web/` | The browser version: its own shaders and settings; the rest is shared, in BBCGameKit |
| `Sources/RocketRaidCore/Course.swift` | Seeded sector generation (terrain, ceilings, city blocks, fortress), distance field |
| `Sources/RocketRaidCore/Game.swift` | Ship, weapons, enemies, fuel, scoring and sector flow |
| `Sources/RocketRaidApp/Renderer.swift`, `Shaders.swift` | Metal pipeline and shaders |
| `Sources/RocketRaidApp/Art.swift`, `RetroArt.swift`, `Atlas.swift`, `IconRenderer.swift` | Vector & BBC Micro sprite art, glyphs, app icon |
| `Sources/RocketRaidApp/GameScene.swift`, `Effects.swift`, `Batch.swift` | Screens, camera, HUD, particles |
| `Sources/RocketRaidApp/BBCFrame.swift` | The 4:3 picture and the function-key strip |
| `Sources/RocketRaidApp/Audio.swift` | Chip synthesiser and music |
| `Sources/RocketRaidApp/Input.swift`, `main.swift` | Keyboard, mouse, trackpad, controllers, window |

## History

- **v1.8** — A connected controller no longer rumbles with the engine when KEYS or MOUSE is chosen on `F8`. A web version, built from the same source.
- **v1.7** — With MOUSE chosen on `F8`, a click on the picture starts the game; with KEYS or JOYSTICK it does nothing.
- **v1.6** — Clearer title page and a clean start: A clearer title page: the lettering stands on dark panels, so the scene no longer shows through it. A clean start: the key or button that starts a game is no longer also taken as your first move or shot in it.
- **v1.5** — The game starts in the BBC Micro picture the first time and remembers the display last chosen with `F12`.
- **v1.4** — The game pauses when the controller disconnects, a low-battery warning, and a clearer pause screen.
- **v1.3** — The BBC frame: a 4:3 picture over a strip of twelve BBC function keys, a score line along the top, a new title page with High Scores / Controls / Briefing pages, a plain pause screen, and `F8` to choose keys, mouse or joystick. Arcade CRT removed (`F12` toggles Hi-Res / BBC Micro); solid page backgrounds; refreshed User Guide and screenshots.
- **v1.2** — Authentic 1982 BBC Micro 8-bit pixel-art sprites and rebuilt Arcade CRT mode; warm F-Mixolydian synth-rock chip music and softened SFX; progressive non-linear joystick curve with finer vertical control; redesigned volcanic-cavern app icon; refreshed User Guide and screenshots.
- **v1.1** — Renamed from Sortie to Rocket Raid, refined HUD and sector flow, and added the illustrated PDF User Guide generator.
- **v1.0** — Initial release (as Sortie).
