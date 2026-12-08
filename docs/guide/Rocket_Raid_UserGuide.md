---
title: Rocket Raid
subtitle: Classic BBC Micro & Arcade remake for macOS, version 1.2
cover: ../11_micro.png
cover_alt: BBC Micro mode
palette: 3F4A00 7A8F00 F2F6D9
---
A native macOS remake of the Acornsoft BBC Micro classic **Rocket Raid** (itself inspired by the arcade classic *Scramble*), built in Swift with AppKit, Metal, AVFoundation, GameController and CoreHaptics — zero external dependencies.

You fly low through six hostile sectors with a forward laser and gravity bombs, hitting fuel depots to keep your tanks topped up, and destroy the command core at the end of the fortress. Play in authentic **BBC Micro** mode, or switch at any time to **Arcade CRT** or **Modern HD**.

# Gallery

| ![Title screen](../00_title.png) | ![Metropolis](../05_sector_5.png) |
|---|---|
| ![Arcade CRT](../10_crt.png) | ![Caverns](../04_sector_4.png) |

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
- **Rules**: fuel burns constantly and depots refill it. Rockets score 50 on the ground and 80 in the air, depots 150, drones 100, and radar beacons 100–300. Extra ship every 10,000. A sector progress strip runs across the top.
- **Renderer** (Metal, everything drawn in code):
  - Distance-field terrain with strata, topsoil, cratered regolith, lit tower blocks and riveted fortress plate, each outlined in its sector's glowing primary colour.
  - Dynamic lights with soft shadows from the engine, rocket exhaust, meteors, laser bolts and explosions.
  - Parallax mountain ranges and a city skyline, a lit moon, stars and cavern back-walls.
  - HDR bloom with ACES tone mapping.
  - Three display modes (G): **Modern HD**, **Arcade CRT** (authentic 8-bit pixel art with CRT scanlines, phosphor bloom, and subtle curvature), and **BBC Micro** (crisp 1982 BBC Micro 8-bit pixel art).
- **Art**: high-resolution Core Graphics vector art (`Art.swift`) for **Modern HD**, paired with authentic 1982 BBC Micro pixel-art sprites (`RetroArt.swift`) for **BBC Micro** and **Arcade CRT**, plus a custom volcanic-cavern app icon (`IconRenderer.swift`).
- **Sound**: a warm real-time chip synthesiser (triangle, sine, and warm-saw oscillators with LFSR noise, filtering, and reverb). It plays laser zaps, whistling bombs, rocket launches, explosions, low-fuel warnings, a heroic F-Mixolydian synth-rock title theme, softened retro SFX, and jingles.
- **High scores**: top 8 with initials, saved to `~/Library/Application Support/Rocket Raid/highscores.json`.

# Controls

| Action | Keyboard | Mouse / trackpad | DualSense | Xbox |
|---|---|---|---|---|
| Fly | ← → ↑ ↓ or W A S D | The ship follows the pointer | Left stick or D-pad | Left stick or D-pad |
| Fire laser | Space, Return or J | Click and hold | R2, ✕ or R1 | RT, A or RB |
| Drop bomb | Shift, Z, X or B | Right click / two-finger click / Force Click | L2, □, L1 or ○ | LT, X, LB or B |
| Pause | Esc or P |  | Options | Menu |

Also: M mute, G display mode, F (or ⌃⌘F) full screen.

On a DualSense, R2 has a gun-trigger break and the light bar shows your fuel. Both DualSense and Xbox controllers get impact haptics. Analogue thumbsticks use a progressive non-linear response curve with a small radial deadzone and extra-gentle vertical precision near centre, ramping smoothly to full speed at full deflection. Pair either over Bluetooth in System Settings before launching.

# Installing a release
1. Download Rocket-Raid-v1.2-macOS-arm64.dmg (or the .zip) from the [Releases](https://github.com/Redbreva/Rocket-Raid/releases) page. It needs a Mac with Apple silicon and macOS 14 or later.
2. Open the disk image and drag **Rocket Raid** into **Applications**.
3. The app is ad-hoc signed, not notarised, so macOS blocks it the first time. Try to open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**. Or run xattr -dr com.apple.quarantine "/Applications/Rocket Raid.app" in Terminal.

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
./package_release.sh 1.2
```

# Layout

| Path | What |
|---|---|
| `Sources/RocketRaidCore/Course.swift` | Seeded sector generation (terrain, ceilings, city blocks, fortress), distance field |
| `Sources/RocketRaidCore/Game.swift` | Ship, weapons, enemies, fuel, scoring and sector flow |
| `Sources/RocketRaidApp/Renderer.swift`, `Shaders.swift` | Metal pipeline and shaders |
| `Sources/RocketRaidApp/Art.swift`, `RetroArt.swift`, `Atlas.swift`, `IconRenderer.swift` | Vector & BBC Micro sprite art, glyphs, app icon |
| `Sources/RocketRaidApp/GameScene.swift`, `Effects.swift`, `Batch.swift` | Screens, camera, HUD, particles |
| `Sources/RocketRaidApp/Audio.swift` | Chip synthesiser and music |
| `Sources/RocketRaidApp/Input.swift`, `main.swift` | Keyboard, mouse, trackpad, controllers, window |

# History

- **v1.2** — Authentic 1982 BBC Micro 8-bit pixel-art sprites and rebuilt Arcade CRT mode; warm F-Mixolydian synth-rock chip music and softened SFX; progressive non-linear joystick curve with finer vertical control; redesigned volcanic-cavern app icon; refreshed User Guide and screenshots.
- **v1.1** — Renamed from Sortie to Rocket Raid, refined HUD and sector flow, and added the illustrated PDF User Guide generator.
- **v1.0** — Initial release (as Sortie).
