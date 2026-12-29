---
title: Rocket Raid
subtitle: macOS Native Edition — Version 1.8
cover: ../05_sector_5.png
cover_alt: Rocket Raid Metropolis sector in Hi-Res
palette: 3F4A00 7A8F00 F2F6D9
---
Fly low across six hostile scrolling sectors armed with a forward laser and gravity bombs, raiding fuel depots to keep your tanks full before destroying the fortress command core.

Play in sharp **2027 Hi-Res** with glowing strata terrain, dynamic lighting, and HDR bloom, or switch live (**F12**) to the authentic **1982 BBC Micro** 8-bit pixel picture. Supports keyboard, mouse, and DualSense / Xbox game controllers.

# Background

Acornsoft's 1982 BBC Micro hit **Rocket Raid** adapted the thrilling side-scrolling endurance of *Scramble* into six distinct, tightly paced sectors — from launching ground rockets and homing drone packs to claustrophobic caverns and towering city rooftops.

This native macOS edition preserves that classic six-sector gauntlet inside the standard BBC function-key frame, adding progressive non-linear analog stick control, DualSense adaptive trigger resistance and fuel-reactive light bar, and warm F-Mixolydian synth-rock music.

# Gallery

| ![Title page](../00_title.png) | ![Metropolis](../05_sector_5.png) |
|---|---|
| ![Title page (BBC Micro)](../10_title_micro.png) | ![Caverns](../04_sector_4.png) |

# How to Play

- **Goal:** Thread all **six sectors** to destroy the fortress **Command Core** — miss it and you loop around again at higher speed and aggression.
- **Fuel & Scoring:** Fuel drains constantly, so bomb or shoot **Fuel Depots** (**150 pts**) to refill. Ground rockets score **50 pts** (**80 pts** airborne), drones **100 pts**, and radar beacons **100–300 pts**. Earn an extra ship every **10,000 points**.

## The Six Sectors

| Sector | Hazard |
|---|---|
| **Highlands** | Ground rockets that launch upward as you pass |
| **Drone Field** | Packs of interceptor drones, some homing |
| **Meteor Belt** | Indestructible meteors streaking in low |
| **Caverns** | A closing rocky ceiling lined with stalactites |
| **Metropolis** | Tight city towers with rooftop targets |
| **Fortress** | Armoured bastions leading to the Command Core |

| ![High scores (F5)](../07_high_scores.png) | ![Briefing (F7)](../09_briefing.png) |
|---|---|

\pagebreak

# The Screen & Function Keys

The game fills a fixed **4:3 picture (1024 × 768)** above a strip of twelve red BBC function keys, inside an aspect-locked window that letterboxes cleanly in full screen.

- **Top bar:** your **SCORE** (left), the **HIGH** score (centre), and the current **SECTOR** (right).
- **Bottom bar:** spare ships (left), the six-sector progress strip (centre), and your live **FUEL** gauge (right).
- **Function-key strip:** press a function key or click it directly. Blue keys are active; dimmed keys are unavailable right now.

## Function Keys

| Key | What It Does |
|---|---|
| F1 | **PLAY** from the title screen; **RESUME** when paused |
| F2 | **PAUSE** and resume gameplay |
| F3 | **SOUND** effects on / off (also **M**) |
| F4 | **MUSIC** on / off |
| F5 | **HI-SCORES:** view the top 8 pilots (title screen) |
| F6 | **CONTROLS:** view keyboard, mouse, and controller bindings (title screen) |
| F7 | **BRIEFING:** view mission rules and target scoring (title screen) |
| F8 | **CONTROL:** switch between **KEYS**, **MOUSE**, and **JOYSTICK** (title screen or paused) |
| F9 | Not used |
| F10 | **FULLSCRN:** toggle full screen (also **F** or **⌃⌘F**) |
| F11 | **END GAME / TITLE:** end the current run and return to the title screen |
| F12 | **HI-RES:** switch live between **2027 Hi-Res** and **1982 BBC Micro** modes (also **G**) |

\pagebreak

# Controls & Game Controllers

The keyboard always works. On the title screen or while paused, press **F8** to choose **KEYS**, **MOUSE**, or **JOYSTICK** (DualSense / Xbox). With **JOYSTICK**, a controller that can rumble does so faintly with the engine, and harder for shots and explosions. Thumbsticks use a progressive response curve for gentle vertical control near centre. On DualSense, **R2** features a trigger break and the light bar shifts with remaining fuel. If a controller disconnects or runs flat mid-game, **Rocket Raid pauses automatically** — reconnect to resume on controller, or keep playing on keyboard. A non-blocking low-battery banner appears at **20% or below**. You can also pause or end a game from the **Game** menu in the macOS menu bar.

| Action | Keyboard | Mouse / Trackpad (F8 MOUSE) | DualSense / Xbox (F8 JOYSTICK) |
|---|---|---|---|
| Start | Space, Return, or F1 | Click the picture | ✕ / A |
| Fly | ← → ↑ ↓ or W A S D | Ship follows the pointer | Left stick or D-pad |
| Fire laser | Space, Return, J, or Ctrl | Click and hold | R2, ✕, or R1 / RT, A, or RB |
| Drop bomb | Shift, Z, X, B, or K | Right-click / Force Click | L2, □, L1, or ○ / LT, X, LB, or B |
| Pause / Resume | F2, Esc, or P | — | Options / Menu |

# Display, Audio & Saves

- **Display Modes:** Press **F12** (or **⌘G**) at any time to switch between **Hi-Res** (distance-field strata terrain, cratered regolith, lit towers, dynamic exhaust/blast lights, HDR bloom) and **BBC Micro** (authentic 1982 8-bit pixel sprites and crisp retro geometry). The first time you play, the game starts in the BBC Micro picture; after that it starts in whichever you used last.
- **Audio:** Warm real-time stereo synthesis (triangle, sine, warm-saw, and LFSR noise through reverb) with an F-Mixolydian synth-rock title theme, whistling bombs, and low-fuel warnings.
- **High Scores:** Top 8 pilots with initials are saved automatically to `~/Library/Application Support/Rocket Raid/highscores.json`.

# Credits

- **Original game:** *Rocket Raid* (1982, Acornsoft, BBC Micro), inspired by *Scramble* (1981, Konami).
- **macOS Edition:** Native Swift, AppKit, Metal, AVFoundation, GameController, and CoreHaptics build with zero external runtime dependencies.
