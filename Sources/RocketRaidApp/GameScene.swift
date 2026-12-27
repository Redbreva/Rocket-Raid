import AppKit
import BBCController
import BBCFrame
import simd
import RocketRaidCore

@inline(__always) func v2(_ v: Vec2) -> SIMD2<Float> { SIMD2(Float(v.x), Float(v.y)) }

protocol GameSceneHost: AnyObject {
    func toggleFullscreen()
    func quitApp()
}

struct Banner {
    var title: String
    var subtitle: String
    var time: Double
    var duration: Double
    var tint: RGBA
}

/// Colours for each sector; the edge colours are the bright primaries of an 8-colour home micro.
struct SectorPalette {
    var rockA: RGBA, rockB: RGBA, rockC: RGBA, edge: RGBA
    var skyTop: RGBA, skyBottom: RGBA, cave: RGBA, moon: RGBA

    static let all: [SectorPalette] = [
        // Highlands: green
        SectorPalette(rockA: color(0.34, 0.27, 0.2), rockB: color(0.46, 0.36, 0.25), rockC: color(0.42, 0.56, 0.26),
                      edge: color(0.35, 1.0, 0.35), skyTop: color(0.02, 0.03, 0.1), skyBottom: color(0.36, 0.2, 0.32),
                      cave: color(0.08, 0.06, 0.05), moon: color(0.95, 0.9, 0.8)),
        // Drone field: magenta
        SectorPalette(rockA: color(0.36, 0.22, 0.3), rockB: color(0.5, 0.3, 0.38), rockC: color(0.66, 0.46, 0.5),
                      edge: color(1.0, 0.32, 0.9), skyTop: color(0.03, 0.01, 0.08), skyBottom: color(0.3, 0.1, 0.3),
                      cave: color(0.08, 0.04, 0.08), moon: color(0.9, 0.8, 0.95)),
        // Meteor belt: yellow
        SectorPalette(rockA: color(0.4, 0.37, 0.33), rockB: color(0.52, 0.48, 0.42), rockC: color(0.66, 0.62, 0.55),
                      edge: color(1.0, 0.86, 0.25), skyTop: color(0.01, 0.01, 0.03), skyBottom: color(0.24, 0.12, 0.05),
                      cave: color(0.07, 0.06, 0.05), moon: color(1.0, 0.75, 0.55)),
        // Caverns: cyan
        SectorPalette(rockA: color(0.26, 0.3, 0.38), rockB: color(0.36, 0.42, 0.52), rockC: color(0.5, 0.58, 0.66),
                      edge: color(0.25, 0.92, 1.0), skyTop: color(0.0, 0.02, 0.06), skyBottom: color(0.05, 0.14, 0.24),
                      cave: color(0.07, 0.09, 0.13), moon: color(0.8, 0.9, 1.0)),
        // Metropolis: blue
        SectorPalette(rockA: color(0.2, 0.22, 0.28), rockB: color(0.28, 0.3, 0.36), rockC: color(0.4, 0.44, 0.5),
                      edge: color(0.35, 0.55, 1.0), skyTop: color(0.01, 0.01, 0.05), skyBottom: color(0.12, 0.08, 0.26),
                      cave: color(0.05, 0.05, 0.08), moon: color(0.85, 0.85, 1.0)),
        // Fortress: red
        SectorPalette(rockA: color(0.3, 0.22, 0.2), rockB: color(0.4, 0.3, 0.26), rockC: color(0.55, 0.45, 0.4),
                      edge: color(1.0, 0.25, 0.15), skyTop: color(0.03, 0.0, 0.01), skyBottom: color(0.32, 0.06, 0.04),
                      cave: color(0.1, 0.06, 0.06), moon: color(1.0, 0.6, 0.5))
    ]

    static func blended(at x: Double) -> SectorPalette {
        let L = Course.sectorLength
        let i = clamp(Int(x / L), 0, all.count - 1)
        let local = x - Double(i) * L
        var t: Float = 0
        var j = i
        if local > L - 400, i + 1 < all.count { t = Float((local - (L - 400)) / 800); j = i + 1 }
        if local < 400, i > 0 { t = Float((400 - local) / 800); j = i - 1 }
        let a = all[i], b = all[j]
        return SectorPalette(rockA: lerp(a.rockA, b.rockA, t), rockB: lerp(a.rockB, b.rockB, t), rockC: lerp(a.rockC, b.rockC, t),
                             edge: lerp(a.edge, b.edge, t), skyTop: lerp(a.skyTop, b.skyTop, t),
                             skyBottom: lerp(a.skyBottom, b.skyBottom, t), cave: lerp(a.cave, b.cave, t),
                             moon: lerp(a.moon, b.moon, t))
    }
}

/// Owns the session, screens, camera, effects, audio and HUD, and builds each frame.
/// Owns the session, screens, camera, effects, audio and HUD, and builds each frame.
final class GameScene {
    enum Screen { case title, playing, paused, initials }
    /// The title page's extra pages, on F5, F6 and F7.
    enum Page { case none, scores, controls, briefing }

    let atlas: Atlas
    let renderer: Renderer
    let audio: AudioEngine
    let input: InputManager
    let effects = Effects()
    let scores = HighScoreStore()
    let course: Course
    weak var host: GameSceneHost?

    private(set) var screen: Screen = .title
    var displayMode: DisplayMode = .modern
    private var game: Game?
    private var time = 0.0
    private var accumulator = 0.0
    private let fixedStep = 1.0 / 120.0

    // Camera (world units). The play field shows 600 units of the course's height and fills the 4:3 picture
    // between the score line along the top (44 of the picture's 768 points) and a 24-point band along the
    // bottom (spare ships, sector progress and fuel). `cam` is the centre of the play field.
    private var cam = SIMD2<Float>(0, 380)
    private static let fieldWorldHeight: Float = 600
    private let viewWorldHeight: Float = GameScene.fieldWorldHeight * 768 / 700
    /// How far the picture's centre sits above the play field's (the top band is 20 points deeper than the bottom one).
    private let pictureLift: Float = GameScene.fieldWorldHeight * 10 / 700
    private var viewPoints = CGSize(width: 1024, height: 768)
    private var pixelHeight: Float = 1536
    private var titleX = 0.0

    // UI state
    private var banner: Banner?
    private var fade: Float = 0
    private var gameOverTime = 0.0
    private var initials: [Character] = ["A", "A", "A"]
    private var initialsCursor = 0
    private var lastPlacedRank: Int?
    private var lastScore = 0
    private var muted = false
    /// F8: keyboard only (the default), or the mouse or a joystick as well; kept between runs.
    let controllerSession: BBCControllerSession
    private var controlMode: ControlMode { controllerSession.mode }
    private var musicOn = true
    private let musicVolumeOn: Double
    private var page: Page = .none
    private var trailClock = 0.0
    /// The function-key strip's place in the host view (points, y up), the view's size, and the key under the mouse.
    var stripRect: CGRect = .zero
    var hostViewSize: CGSize = .zero
    var stripHover: Int?

    init(renderer: Renderer, audio: AudioEngine, input: InputManager) {
        self.renderer = renderer
        self.atlas = renderer.atlas
        self.audio = audio
        self.input = input
        self.controllerSession = BBCControllerSession(monitor: input.controllerMonitor, allowedModes: [.keys, .mouse, .joystick])
        input.setDevices(mouse: controllerSession.isMouseActive, controller: controllerSession.isJoystickActive)
        musicVolumeOn = audio.musicVolume
        course = Course()
        renderer.setCourse(course)
        effects.course = course
        titleX = 900
        audio.startSong(Song.title, loop: true)
    }

    private var viewHalfWidth: Double {
        Double(viewWorldHeight / 2) * Double(viewPoints.width / max(1, viewPoints.height))
    }

    private var isTitle: Bool { screen == .title }
    private var isEntry: Bool { screen == .initials }
    private var isRetro: Bool { displayMode != .modern }

    // MARK: Screens

    func startGame(at sector: Int = 0) {
        controllerSession.clearPauseBanner()
        input.dropStartKeys()
        let g = Game(seed: UInt64(Date().timeIntervalSince1970), course: course, startSector: sector)
        g.viewHalfWidth = viewHalfWidth
        game = g
        screen = .playing
        page = .none
        effects.reset()
        fade = 0
        audio.startSong(nil, loop: false)
        audio.thrustLevel = 0.35
        handle(g.drainEvents())
    }

    private func returnToTitle() {
        controllerSession.clearPauseBanner()
        if let g = game { lastScore = g.score }
        game = nil
        screen = .title
        page = .none
        audio.thrustLevel = 0
        audio.alarmOn = false
        effects.reset()
        audio.startSong(Song.title, loop: true)
        fade = 0
    }

    func pauseIfPlaying() {
        if screen == .playing {
            screen = .paused
            input.clearAll()
        }
    }

    private func resume() {
        controllerSession.clearPauseBanner()
        if screen == .paused { screen = .playing }
    }

    /// Leaves the raid for the title page, by way of the initials if the score makes the table.
    private func abandonRaid() {
        if let g = game, scores.qualifies(g.score) { beginInitials() } else { returnToTitle() }
    }

    func toggleMute() {
        muted.toggle()
        audio.masterMuted = muted
    }

    func toggleMusic() {
        musicOn.toggle()
        audio.musicVolume = musicOn ? musicVolumeOn : 0
    }

    /// F12: Hi-Res or the BBC Micro picture.
    func cycleDisplayMode() {
        displayMode = displayMode == .modern ? .micro : .modern
        UserDefaults.standard.set(displayMode.rawValue, forKey: "displayMode")
    }

    /// The display to start in: Classic the first time the game is run, then the one last chosen.
    func restoreDisplayMode() {
        displayMode = (UserDefaults.standard.object(forKey: "displayMode") as? Int).flatMap(DisplayMode.init(rawValue:)) ?? .micro
    }

    // MARK: Function keys

    /// The twelve keys on the strip, as they stand now.
    func stripKeys() -> [StripKey] {
        let paused = screen == .paused
        let playing = screen == .playing || paused
        return [
            StripKey(label: "F1", title: isTitle ? "PLAY" : (paused ? "RESUME" : "PLAYING"),
                     state: isTitle || paused ? .normal : (isEntry ? .dim : .on)),
            StripKey(label: "F2", title: "PAUSE", status: paused ? "ON" : "", state: playing ? (paused ? .on : .normal) : .dim),
            StripKey(label: "F3", title: "SOUND", status: muted ? "OFF" : "ON"),
            StripKey(label: "F4", title: "MUSIC", status: musicOn ? "ON" : "OFF"),
            StripKey(label: "F5", title: "HI-SCORES", state: isTitle ? (page == .scores ? .on : .normal) : .dim),
            StripKey(label: "F6", title: "CONTROLS", state: isTitle ? (page == .controls ? .on : .normal) : .dim),
            StripKey(label: "F7", title: "BRIEFING", state: isTitle ? (page == .briefing ? .on : .normal) : .dim),
            StripKey(label: "F8", title: "CONTROL", status: controllerSession.mode.title,
                     state: isTitle || paused ? (controllerSession.f8IsHighlighted ? .on : .normal) : .dim),
            .unused(9),
            StripKey(label: "F10", title: "FULLSCRN"),
            StripKey.endGame(isActiveGame: playing, state: playing ? .normal : .dim),
            StripKey(label: "F12", title: "HI-RES", status: isRetro ? "OFF" : "ON", state: isRetro ? .normal : .on),
        ]
    }

    /// A function key pressed, or its button on the strip clicked (1-12).
    func pressKey(_ f: Int) {
        let keys = stripKeys()
        guard (1 ... 12).contains(f), keys[f - 1].state != .dim else { return }
        switch f {
        case 1:
            if isTitle { audio.menuSelect(); startGame() } else if screen == .paused { resume() }
        case 2: if screen == .paused { resume() } else { pauseIfPlaying() }
        case 3: toggleMute()
        case 4: toggleMusic()
        case 5: page = page == .scores ? .none : .scores; audio.menuMove()
        case 6: page = page == .controls ? .none : .controls; audio.menuMove()
        case 7: page = page == .briefing ? .none : .briefing; audio.menuMove()
        case 8:
            controllerSession.cycleMode()
            input.setDevices(mouse: controllerSession.isMouseActive, controller: controllerSession.isJoystickActive)
            audio.menuMove()
        case 10: host?.toggleFullscreen()
        case 11: abandonRaid()
        case 12: cycleDisplayMode()
        default: break
        }
    }

    // MARK: Update

    func update(dt rawDt: Double, viewPoints: CGSize, pixelHeight: CGFloat) {
        let dt = min(rawDt, 0.1)
        self.viewPoints = viewPoints
        self.pixelHeight = Float(pixelHeight)
        time += dt
        fade = min(1, fade + Float(dt) * 1.6)
        game?.viewHalfWidth = viewHalfWidth

        let isPausedState = (screen == .paused)
        let isActivePlaying = (screen == .playing)
        let ctrlTick = controllerSession.tick(dt: dt, isPlaying: isActivePlaying, isPaused: isPausedState, allowBatteryPopup: isActivePlaying || isTitle)
        input.setDevices(mouse: controllerSession.isMouseActive, controller: controllerSession.isJoystickActive)
        if ctrlTick.shouldAutoPause { pauseIfPlaying() }
        for (code, f) in KeyStrip.fKeyCodes where input.wasPressed(code) { pressKey(f) }
        if input.wasPressed(InputManager.K.m) && !isEntry { toggleMute() }
        if input.wasPressed(InputManager.K.g) && !isEntry { cycleDisplayMode() }
        if input.wasPressed(InputManager.K.f) && !isEntry { host?.toggleFullscreen() }

        switch screen {
        case .title: updateTitle(dt)
        case .playing: updatePlaying(dt)
        case .paused: updatePaused(dt)
        case .initials: updateInitials(dt)
        }

        if var b = banner {
            b.time += dt
            banner = b.time < b.duration ? b : nil
        }
        effects.update(dt: Float(dt))
        input.updateFeedback(thrust: screen == .playing ? 1 : 0, fuelFraction: Float((game?.fuel ?? Game.maxFuel) / Game.maxFuel),
                             alarm: screen == .playing && (game?.fuel ?? 100) < 25, time: time, active: screen == .playing)
        input.endFrame()
    }

    private func updateTitle(_ dt: Double) {
        titleX += 110 * dt
        if titleX > course.length - 400 { titleX = 900 }
        cam = SIMD2(Float(titleX), 330)
        let m = input.menu()
        // A click counts only with MOUSE chosen on F8.
        if page != .none, m.back || input.mouseClicked { page = .none; audio.menuMove(); return }
        if m.confirm || input.mouseClicked {
            audio.menuSelect()
            startGame()
        }
    }

    private func updatePaused(_ dt: Double) {
        audio.thrustLevel = 0
        audio.alarmOn = false
        let m = input.menu()
        // The drop-out screen offers Space for the keys
        if m.pause || m.back || (controllerSession.pauseBanner == .disconnected && m.confirm) { resume() }
    }

    private func beginInitials() {
        screen = .initials
        initials = ["A", "A", "A"]
        initialsCursor = 0
        audio.thrustLevel = 0
        audio.alarmOn = false
        audio.startSong(Song.title, loop: true)
    }

    private func updateInitials(_ dt: Double) {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .")
        for ch in input.typedCharacters {
            let up = Character(ch.uppercased())
            if letters.contains(up) && up != " " {
                initials[initialsCursor] = up
                initialsCursor = min(2, initialsCursor + 1)
                audio.menuMove()
            }
        }
        if input.wasPressed(InputManager.K.delete) { initialsCursor = max(0, initialsCursor - 1) }
        let m = input.menu()
        func shift(_ d: Int) {
            let i = letters.firstIndex(of: initials[initialsCursor]) ?? 0
            initials[initialsCursor] = letters[(i + d + letters.count) % letters.count]
            audio.menuMove()
        }
        if m.up { shift(1) }
        if m.down { shift(-1) }
        if m.left { initialsCursor = max(0, initialsCursor - 1) }
        if m.right { initialsCursor = min(2, initialsCursor + 1) }
        let enter = input.wasPressed(InputManager.K.enter) || input.wasPressed(InputManager.K.keypadEnter)
        if enter || (m.confirm && !input.wasPressed(InputManager.K.space)) {
            if initialsCursor < 2 && !enter && input.lastDevice.isController {
                initialsCursor += 1
                audio.menuMove()
                return
            }
            if let g = game {
                lastPlacedRank = scores.insert(HighScoreEntry(initials: String(initials), score: g.score, planet: g.missions + 1))
            }
            audio.menuSelect()
            returnToTitle()
        }
    }

    private func updatePlaying(_ dt: Double) {
        guard let g = game else { return }
        let m = input.menu()
        if m.pause {
            screen = .paused
            return
        }
        let state = input.gameplay(toWorld: { [unowned self] p in self.screenToWorld(p) })
        accumulator += dt
        var steps = 0
        while accumulator >= fixedStep && steps < 12 {
            g.step(state, dt: fixedStep)
            accumulator -= fixedStep
            steps += 1
        }
        if steps == 12 { accumulator = 0 }
        handle(g.drainEvents())
        continuousEffects(g, dt: dt)
        followCamera(g, dt: dt)

        audio.thrustLevel = (g.phase == .playing && g.ship.alive && g.fuel > 0) ? 0.22 + 0.25 * max(0, (g.ship.velocity.x - g.scrollSpeed) / 240) : 0
        audio.alarmOn = g.phase == .playing && g.ship.alive && g.fuel < 25

        if g.phase == .gameOver {
            gameOverTime += dt
            if gameOverTime > 4.5 {
                gameOverTime = 0
                if scores.qualifies(g.score) { beginInitials() } else { returnToTitle() }
            }
        }
    }

    private func continuousEffects(_ g: Game, dt: Double) {
        let fdt = Float(dt)
        if g.ship.alive && g.phase != .gameOver {
            let boost = Float(max(0.3, min(1, 0.55 + (g.ship.velocity.x - g.scrollSpeed) / 300)))
            effects.exhaust(at: v2(g.ship.engine), dir: SIMD2(-1, 0), shipVel: SIMD2(Float(g.scrollSpeed), 0), amount: boost * 0.8, dt: fdt)
        }
        trailClock += dt
        let emit = trailClock > 0.03
        if emit { trailClock = 0 }
        for r in g.rockets where r.alive && r.state == .flying {
            effects.exhaust(at: v2(r.position) + SIMD2(0, -2), dir: SIMD2(0, -1), shipVel: .zero, amount: 1, dt: fdt)
            if emit { effects.smokePuff(at: v2(r.position) + SIMD2(0, -8), tint: color(0.7, 0.7, 0.72, 0.25), rise: 8) }
        }
        if emit {
            for m in g.meteors {
                let p = v2(m.position)
                effects.add(Particle(p: p + SIMD2(Float(m.radius) * 0.6, 0), v: SIMD2(40, 6), life: 0.5, maxLife: 0.5,
                                     size0: Float(m.radius) * 1.6, size1: Float(m.radius) * 0.4,
                                     c0: glow(color(1, 0.55, 0.15), 1.8), c1: glow(color(0.9, 0.2, 0.05), 0), sprite: Effects.S.dot))
                effects.smokePuff(at: p + SIMD2(Float(m.radius), 0), tint: color(0.35, 0.3, 0.28, 0.3), rise: 4)
            }
            if let c = g.core, !c.alive, effects.r(0, 1) < 0.5 {
                effects.smokePuff(at: v2(c.base) + SIMD2(effects.r(-50, 50), 20), tint: color(0.2, 0.18, 0.18, 0.4), rise: 40)
            }
        }
    }

    /// Horizontal camera locked to the scroll; vertical eases towards the ship within the course.
    private func followCamera(_ g: Game, dt: Double) {
        let half = GameScene.fieldWorldHeight / 2
        let lo = half - 30, hi = 760 - half + 40
        // Keep the ground in view: aim between the ship and the terrain beneath the screen centre.
        let ground = Float(g.course.floorAt(g.scrollX))
        let target = min(max(Float(g.ship.position.y) * 0.5 + ground * 0.5 + 90, lo), hi)
        let k = min(1, Float(dt) * 3)
        cam = SIMD2(Float(g.scrollX), cam.y + (target - cam.y) * k)
    }

    private func screenToWorld(_ p: CGPoint) -> Vec2 {
        let scale = Double(viewWorldHeight) / Double(viewPoints.height)
        return Vec2(Double(cam.x) + (Double(p.x) - Double(viewPoints.width) / 2) * scale,
                    Double(cam.y + pictureLift) + (Double(p.y) - Double(viewPoints.height) / 2) * scale)
    }

    // MARK: Events

    private func pan(_ p: Vec2) -> Double {
        Double(max(-0.8, min(0.8, (Float(p.x) - cam.x) / (GameScene.fieldWorldHeight * 0.9))))
    }

    private func handle(_ events: [GameEvent]) {
        guard let g = game else { return }
        let pal = SectorPalette.blended(at: g.scrollX)
        for e in events {
            switch e {
            case let .laserFired(p):
                audio.laser()
                effects.muzzle(at: v2(p), angle: 0, tint: color(0.5, 0.95, 1))
                input.rumble(intensity: 0.2, sharpness: 0.9)
            case let .bombDropped(p):
                audio.bombDrop()
                effects.add(Particle(p: v2(p), v: .zero, life: 0.15, maxLife: 0.15, size0: 14, size1: 4,
                                     c0: glow(color(1, 0.8, 0.4), 1.5), c1: glow(color(1, 0.5, 0.2), 0), sprite: Effects.S.dot))
            case let .laserHitGround(p, n):
                effects.sparks(at: v2(p), normal: v2(n), count: 6, tint: pal.edge, speed: 150)
                audio.hitGround(pan: pan(p))
            case let .laserBlocked(p):
                effects.sparks(at: v2(p), normal: SIMD2(-1, 0), count: 8, tint: color(1, 0.6, 0.25), speed: 160)
                audio.clank()
            case let .bombExploded(p):
                effects.explosion(at: v2(p), size: 0.6, tint: color(1, 0.6, 0.25), debris: 4, gravity: 300)
                audio.explosion(big: false, pan: pan(p))
            case let .rocketLaunched(p):
                audio.rocketLaunch(pan: pan(p))
                for _ in 0..<6 { effects.smokePuff(at: v2(p) + SIMD2(effects.r(-14, 14), 4), tint: color(0.7, 0.7, 0.7, 0.3), rise: 20) }
            case let .destroyed(p, kind, airborne):
                let size: Float = kind == .fuel ? 0.9 : (airborne ? 0.7 : 0.65)
                effects.explosion(at: v2(p), size: size, tint: kind == .fuel ? color(1, 0.75, 0.2) : color(1, 0.5, 0.2),
                                  debris: kind == .fuel ? 8 : 6, gravity: 300)
                audio.explosion(big: false, pan: pan(p))
                if kind == .beacon { audio.bonus() }
                input.rumble(intensity: 0.5, sharpness: 0.5, duration: 0.1)
            case let .droneDestroyed(p):
                effects.explosion(at: v2(p), size: 0.6, tint: color(1, 0.35, 0.6), debris: 5, gravity: 300)
                audio.explosion(big: false, pan: pan(p))
            case let .coreHit(p, _):
                effects.sparks(at: v2(p), normal: SIMD2(-1, 0.4), count: 14, tint: color(1, 0.4, 0.2), speed: 220)
                effects.flash(at: v2(p), color: color(1, 0.4, 0.2), intensity: 1.6, radius: 260, life: 0.25)
                audio.coreHit()
                input.rumble(intensity: 0.5, sharpness: 0.6)
            case let .coreDestroyed(p):
                effects.explosion(at: v2(p), size: 2.2, tint: color(1, 0.5, 0.2), debris: 24, gravity: 300)
                effects.screenFlash = RGBA(2.2, 1.8, 1.4, 0)
                effects.shake = 20
                audio.explosion(big: true)
                audio.startSong(Song.sectorClear, loop: false)
                input.rumble(intensity: 1, sharpness: 0.1, duration: 1.0)
                banner = Banner(title: "MISSION COMPLETE", subtitle: "Command core destroyed", time: 0, duration: 4, tint: color(1, 0.85, 0.35))
            case .targetMissed:
                audio.warning()
                banner = Banner(title: "TARGET MISSED", subtitle: "Make another run at the fortress", time: 0, duration: 3,
                                tint: color(1, 0.35, 0.2))
                effects.reset()
            case let .shipDestroyed(p):
                effects.explosion(at: v2(p), size: 1.3, tint: color(1, 0.6, 0.25), debris: 14, gravity: 300)
                effects.screenFlash = color(1, 0.6, 0.3) * 0.5
                audio.explosion(big: true, pan: pan(p))
                input.rumble(intensity: 1, sharpness: 0.3, duration: 0.6)
            case let .fuelGained(n):
                if n > 0 { audio.fuelUp() }
            case .fuelLow:
                audio.warning()
                banner = Banner(title: "FUEL LOW", subtitle: "Bomb or shoot a fuel depot", time: 0, duration: 2.4, tint: color(1, 0.3, 0.15))
            case let .sectorStarted(i):
                let kind = SectorKind(rawValue: i) ?? .highlands
                banner = Banner(title: "SECTOR \(i + 1)  ·  \(kind.name)", subtitle: kind.briefing, time: 0, duration: 3.4,
                                tint: SectorPalette.all[i].edge)
            case .respawned:
                effects.reset()
                fade = 0.3
            case .extraLife:
                audio.extraLife()
                banner = Banner(title: "EXTRA SHIP", subtitle: "", time: 0, duration: 2, tint: color(0.5, 1, 0.6))
            case .gameOver:
                audio.startSong(Song.gameOver, loop: false)
                gameOverTime = 0
            case let .scored(p, pts):
                effects.score(pts, at: v2(p) + SIMD2(0, 20))
            }
        }
    }


    // MARK: Frame building

    func buildFrame(_ frame: FrameData) {
        frame.reset()
        let aspect = Float(viewPoints.width / max(1, viewPoints.height))
        let viewH = viewWorldHeight, viewW = viewH * aspect
        var shakeOff = SIMD2<Float>(0, 0)
        if effects.shake > 0 { shakeOff = SIMD2(effects.r(-1, 1), effects.r(-1, 1)) * effects.shake }
        let c = cam + SIMD2(0, pictureLift) + shakeOff
        frame.worldXform = SIMD4(c.x, c.y, 2 / viewW, 2 / viewH)
        let W = Float(viewPoints.width), H = Float(viewPoints.height)
        frame.hudXform = SIMD4(W / 2, H / 2, 2 / W, 2 / H)
        frame.terrain = terrainUniforms(cam: c, viewW: viewW, viewH: viewH)

        var world = SpriteBatch(atlas: atlas)
        var hud = SpriteBatch(atlas: atlas)
        if let g = game, screen != .title {
            drawWorld(g, into: &world)
        } else {
            drawStaticObjects(into: &world, minX: Double(c.x - viewW), maxX: Double(c.x + viewW))
        }
        effects.draw(into: &world)
        effects.drawTexts(into: &world)

        switch screen {
        case .title: drawTitle(into: &hud, W: W, H: H)
        case .playing: if let g = game { drawHUD(g, into: &hud, W: W, H: H) }
        case .paused:
            if let g = game { drawHUD(g, into: &hud, W: W, H: H) }
            drawPaused(into: &hud, W: W, H: H)
        case .initials: drawInitials(into: &hud, W: W, H: H)
        }
        if controllerSession.showLowBatteryBanner {
            BBCOverlay.drawLowBatteryBanner(percent: controllerSession.lowBatteryToastPercent, time: time, viewWidth: W, viewHeight: H, into: &hud)
        }
        frame.world = world.items
        frame.hud = hud.items
        if stripRect.width > 0, hostViewSize.width > 0 {
            var strip = SpriteBatch(atlas: atlas)
            KeyStrip.draw(stripKeys(), into: &strip, strip: stripRect, hover: stripHover)
            frame.overlay = strip.items
            let vw = Float(hostViewSize.width), vh = Float(hostViewSize.height)
            frame.overlayXform = SIMD4(vw / 2, vh / 2, 2 / vw, 2 / vh)
        }
        let bloomAmt: Float = displayMode == .micro ? 0.0 : 0.85
        frame.composite.a = SIMD4(Float(displayMode.rawValue), bloomAmt, Float(time), fade)
        frame.composite.flash = effects.screenFlash
    }

    private func terrainUniforms(cam c: SIMD2<Float>, viewW: Float, viewH: Float) -> TerrainUniforms {
        let pal = SectorPalette.blended(at: Double(c.x))
        var u = TerrainUniforms()
        u.cam = SIMD4(c.x, c.y, viewW, viewH)
        u.params = SIMD4(Float(time), 1.0, viewH / max(1, pixelHeight), 3.7)
        let isRetro: Float = displayMode == .modern ? 0 : 1
        u.level = SIMD4(Float(course.sdfWidth) * Float(Course.sdfResolution), Float(Course.sdfY1 - Course.sdfY0),
                        Float(Course.sdfY0), isRetro)
        u.rockA = pal.rockA; u.rockB = pal.rockB; u.rockC = pal.rockC; u.edge = pal.edge
        u.skyTop = pal.skyTop; u.skyBottom = pal.skyBottom; u.cave = pal.cave; u.planet = pal.moon

        typealias L = (SIMD4<Float>, SIMD4<Float>)
        func light(_ p: SIMD2<Float>, _ radius: Float, _ k: Float, _ col: RGBA) -> L { (SIMD4(p.x, p.y, radius, k), col) }
        var lights: [L] = []
        var others: [L] = []
        if let g = game, screen != .title {
            if g.ship.alive {
                lights.append(light(v2(g.ship.engine) - SIMD2(10, 0), 220, 1.0, color(1, 0.6, 0.3)))
                lights.append(light(v2(g.ship.nose) + SIMD2(60, -20), 260, 0.35, color(0.75, 0.88, 1)))
            }
            for r in g.rockets where r.alive && r.state == .flying {
                others.append(light(v2(r.position), 200, 1.2, color(1, 0.55, 0.2)))
            }
            for m in g.meteors { others.append(light(v2(m.position), 180, 0.9, color(1, 0.5, 0.15))) }
            if let core = g.core, core.alive {
                let pulse = 0.8 + 0.2 * sinf(Float(time) * 4)
                others.append(light(v2(core.center) + SIMD2(0, 20), 300, (1.2 + Float(core.hitFlash) * 8) * pulse, color(1, 0.3, 0.2)))
            }
            for l in g.lasers { others.append(light(v2(l.position), 110, 0.5, color(0.5, 0.9, 1))) }
        }
        for l in effects.lights {
            let k = l.life / l.maxLife
            others.append((SIMD4(l.p.x, l.p.y, l.radius, l.intensity * k * k), l.color))
        }
        others.sort { a, b in
            let da = abs(a.0.x - c.x), db = abs(b.0.x - c.x)
            return a.0.w / (1 + da / 400) > b.0.w / (1 + db / 400)
        }
        lights.append(contentsOf: others)
        for (i, l) in lights.prefix(6).enumerated() { u.setLight(i, pos: l.0, col: l.1) }
        return u
    }

    // MARK: World drawing

    private func drawRocket(at p: SIMD2<Float>, flying: Bool, into b: inout SpriteBatch) {
        let retro = displayMode != .modern
        b.sprite(retro ? "retroRocket" : "rocket", x: p.x, y: p.y + 17.5, w: 14, h: 35)
        if flying {
            let flick = 0.8 + 0.2 * sinf(Float(time) * 70 + p.x)
            b.segment("bolt", from: p + SIMD2(0, 1), to: p + SIMD2(0, -16 * flick), thickness: retro ? 4 : 8,
                      color: glow(color(1, 0.75, 0.35), retro ? 1.0 : 2.6))
            b.segment("bolt", from: p + SIMD2(0, 1), to: p + SIMD2(0, -8), thickness: retro ? 2 : 4,
                      color: glow(color(1, 1, 0.9), retro ? 1.0 : 2.5))
        }
    }

    private func drawBeacon(at base: SIMD2<Float>, into b: inout SpriteBatch) {
        let retro = displayMode != .modern
        b.sprite(retro ? "retroBeacon" : "beacon", x: base.x, y: base.y + 20, w: 30, h: 40)
        let spin = cosf(Float(time) * 2.2 + base.x * 0.01)
        b.sprite(retro ? "retroDish" : "dish", x: base.x + 2 * spin, y: base.y + 34, w: 18 * max(0.15, abs(spin)) * (spin < 0 ? -1 : 1), h: 18)
        let blink: Float = Int(time * 2 + Double(base.x) * 0.01) % 2 == 0 ? (retro ? 1.0 : 2.5) : 0.3
        b.sprite("dot", x: base.x, y: base.y + 38, w: retro ? 6 : 9, h: retro ? 6 : 9, color: glow(color(1, 0.2, 0.15), blink))
    }

    private func drawStaticObjects(into b: inout SpriteBatch, minX: Double, maxX: Double) {
        let retro = displayMode != .modern
        for s in course.spawns where s.position.x > minX && s.position.x < maxX {
            let p = v2(s.position)
            switch s.kind {
            case .rocket:
                b.sprite(retro ? "retroPad" : "pad", x: p.x, y: p.y + 6.5, w: 40, h: 13)
                drawRocket(at: p + SIMD2(0, 4), flying: false, into: &b)
            case .fuel: b.sprite(retro ? "retroDepot" : "depot", x: p.x, y: p.y + 15, w: 60, h: 30)
            case .beacon: drawBeacon(at: p, into: &b)
            case .core:
                b.sprite(retro ? "retroCore" : "core", x: p.x, y: p.y + 64, w: 160, h: 128)
                if !retro {
                    b.sprite("coreGlow", x: p.x, y: p.y + 64, w: 160, h: 128, color: glow(color(1, 0.3, 0.2), 1.6))
                }
            }
        }
    }

    private func drawWorld(_ g: Game, into b: inout SpriteBatch) {
        let t = Float(time)
        let retro = displayMode != .modern
        let minX = g.scrollX - g.viewHalfWidth - 100, maxX = g.scrollX + g.viewHalfWidth + 100

        // Launch pads (stay after the rocket leaves)
        for r in g.rockets where r.base.x > minX && r.base.x < maxX {
            b.sprite(retro ? "retroPad" : "pad", x: Float(r.base.x), y: Float(r.base.y) + 6.5, w: 40, h: 13)
        }
        for d in g.depots where d.alive && d.base.x > minX && d.base.x < maxX {
            b.sprite(retro ? "retroDepot" : "depot", x: Float(d.base.x), y: Float(d.base.y) + 15, w: 60, h: 30)
        }
        for be in g.beacons where be.alive && be.base.x > minX && be.base.x < maxX {
            drawBeacon(at: v2(be.base), into: &b)
        }
        if let c = g.core {
            let p = v2(c.base)
            if c.alive {
                b.sprite(retro ? "retroCore" : "core", x: p.x, y: p.y + 64, w: 160, h: 128)
                if !retro {
                    let pulse = 0.75 + 0.25 * sinf(t * 4)
                    b.sprite("coreGlow", x: p.x, y: p.y + 64, w: 160, h: 128,
                             color: glow(color(1, 0.3, 0.2), (1.6 + Float(c.hitFlash) * 10) * pulse))
                    b.sprite("dot", x: p.x, y: p.y + 64, w: 120, h: 120, color: glow(color(1, 0.25, 0.15), 0.3 * pulse))
                }
            } else {
                b.sprite(retro ? "retroCoreRuin" : "coreRuin", x: p.x, y: p.y + 64, w: 160, h: 128)
            }
        }
        for r in g.rockets where r.alive && r.position.x > minX && r.position.x < maxX {
            drawRocket(at: v2(r.position) + SIMD2(0, r.state == .waiting ? 4 : 0), flying: r.state == .flying, into: &b)
        }
        for d in g.drones where d.alive {
            let p = v2(d.position)
            let tilt = retro ? 0 : sinf(Float(d.phase)) * 0.15
            b.sprite(retro ? "retroDrone" : "drone", x: p.x, y: p.y, w: 34, h: 25.5, rotation: tilt)
            if !retro {
                b.sprite("droneEye", x: p.x, y: p.y, w: 34, h: 25.5, rotation: tilt,
                         color: glow(color(1, 0.15, 0.3), 1.8 + 0.6 * sinf(t * 10 + p.x)))
                // Rotor blur
                for dy: Float in [-9.5, 9.5] {
                    b.segment("beam", from: p + SIMD2(-12, dy), to: p + SIMD2(12, dy), thickness: 3,
                              color: glow(color(0.8, 0.85, 0.9), 0.35 + 0.2 * sinf(t * 50)))
                }
            }
        }
        for m in g.meteors {
            let p = v2(m.position)
            let s = Float(m.radius) * 2.3
            if !retro {
                b.sprite("dot", x: p.x + Float(m.radius) * 0.4, y: p.y, w: s * 2.2, h: s * 1.6, color: glow(color(1, 0.45, 0.1), 0.6))
            }
            b.sprite(retro ? "retroMeteor" : "meteor", x: p.x, y: p.y, w: s, h: s, rotation: retro ? 0 : Float(m.angle))
        }

        // Ship
        if g.ship.alive {
            let s = g.ship
            let p = v2(s.position)
            let rot = Float(s.pitch) * 0.16
            let engine = v2(s.engine)
            let flick = 0.85 + 0.15 * sinf(t * 60)
            let boost = Float(max(0.4, min(1.2, 0.6 + (s.velocity.x - g.scrollSpeed) / 300)))
            if g.fuel > 0 {
                b.segment("bolt", from: engine, to: engine - SIMD2(22 * boost * flick, 0), thickness: retro ? 5 : 9,
                          color: glow(color(0.6, 0.85, 1), retro ? 1.0 : 2.4))
                b.segment("bolt", from: engine, to: engine - SIMD2(11 * boost, 0), thickness: retro ? 2.5 : 4,
                          color: glow(color(1, 1, 1), retro ? 1.0 : 2.4))
            }
            b.sprite(retro ? "retroShip" : "ship", x: p.x, y: p.y, w: 46, h: 23, rotation: rot)
            if !retro {
                b.sprite("shipLights", x: p.x, y: p.y, w: 46, h: 23, rotation: rot, color: glow(color(0.5, 0.85, 1), 1.3))
                let blink = Int(time * 1.6) % 2 == 0
                b.sprite("dot", x: p.x - 17, y: p.y + 10, w: blink ? 8 : 4, h: blink ? 8 : 4, color: glow(color(1, 0.15, 0.1), blink ? 2.5 : 0.6))
            }
        }

        // Weapons
        for l in g.lasers {
            let p = v2(l.position)
            b.segment("bolt", from: p - SIMD2(30, 0), to: p, thickness: retro ? 3 : 5, color: glow(color(0.55, 0.95, 1), retro ? 1.2 : 3.2))
            if !retro {
                b.sprite("dot", x: p.x, y: p.y, w: 12, h: 12, color: glow(color(0.6, 0.95, 1), 0.7))
            }
        }
        for bomb in g.bombs {
            let p = v2(bomb.position)
            let ang = atan2f(Float(bomb.velocity.y), Float(bomb.velocity.x))
            b.sprite(retro ? "retroBomb" : "bomb", x: p.x, y: p.y, w: 14, h: 7, rotation: ang)
        }
    }

    // MARK: HUD

    private let black = RGBA(0, 0, 0, 1)
    private let labelBlue = color(0.37, 0.82, 1.0)
    private let gold = color(1, 0.85, 0.45)
    private let grey = color(0.56, 0.64, 0.75)
    private let ink = color(0.88, 0.94, 1)

    /// The score line along the top of the picture, as on the BBC: SCORE, HIGH and SECTOR, on its own black band.
    private func drawScoreLine(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        let style: FontStyle = isRetro ? .mono : .display
        let size = (isRetro ? 19 : 24) * s, track = (isRetro ? 1 : 3) * s
        let y = H - 32 * s
        let value = color(0.97, 0.98, 1.0)
        let score = game?.score ?? lastScore
        h.rect(x: 0, y: H - 44 * s, w: W, h: 44 * s, color: black)
        func pair(_ label: String, _ v: String, _ x: Float, _ align: TextAlign, _ lc: RGBA) {
            let lw = h.textWidth(label + "  ", size: size, style: style, tracking: track)
            let total = lw + h.textWidth(v, size: size, style: style, tracking: track)
            let x0 = align == .left ? x : (align == .center ? x - total / 2 : x - total)
            h.text(label, x: x0, y: y, size: size, style: style, color: lc, tracking: track)
            h.text(v, x: x0 + lw, y: y, size: size, style: style, color: value, tracking: track)
        }
        pair("SCORE", String(format: "%07d", score), 32 * s, .left, labelBlue)
        pair("HIGH", String(format: "%07d", max(score, scores.entries.first?.score ?? 0)), W / 2, .center, color(1.0, 0.85, 0.43))
        pair("SECTOR", "\((game?.sectorIndex ?? 0) + 1)", W - 32 * s, .right, labelBlue)
    }

    /// The band along the bottom of the picture, under the play field.
    private func drawBottomBand(into h: inout SpriteBatch, W: Float, H: Float) {
        h.rect(x: 0, y: 0, w: W, h: 24 * H / 768, color: black)
    }

    private func drawHUD(_ g: Game, into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        let bright = color(0.95, 0.97, 1)
        drawScoreLine(into: &h, W: W, H: H)
        drawBottomBand(into: &h, W: W, H: H)

        // Spare ships along the bottom left.
        for i in 0..<min(g.lives, 8) {
            h.sprite(isRetro ? "retroShip" : "ship", x: (44 + Float(i) * 36) * s, y: 12 * s, w: 30 * s, h: 15 * s)
        }

        // The six sectors' progress in the middle, each in its own colour.
        let segW = 52 * s, gap = 6 * s
        let x0 = W / 2 - (segW * 6 + gap * 5) / 2
        for i in 0..<6 {
            let x = x0 + Float(i) * (segW + gap)
            let col = SectorPalette.all[i].edge
            h.rect(x: x, y: 8 * s, w: segW, h: 8 * s, color: color(0.12, 0.14, 0.18, 1))
            var fillFrac: Float = 0
            if i < g.sectorIndex { fillFrac = 1 } else if i == g.sectorIndex { fillFrac = Float(g.sectorProgress) }
            if fillFrac > 0 {
                h.rect(x: x, y: 8 * s, w: segW * fillFrac, h: 8 * s, color: isRetro ? col : glow(col, i == g.sectorIndex ? 1.5 : 0.6))
            }
        }

        // Fuel along the bottom right.
        let fuel = Float(g.fuel)
        let frac = fuel / Float(Game.maxFuel)
        let gw = 180 * s, gh = 8 * s
        let gx = W - 32 * s - gw, gy = 8 * s
        let low = fuel < 25
        let fuelCol = fuel > 50 ? color(0.3, 1, 0.6) : (low ? color(1, 0.2, 0.1) : color(1, 0.7, 0.15))
        let blink: Float = low ? (Int(time * 4) % 2 == 0 ? 1 : 0.35) : 1
        h.rect(x: gx, y: gy, w: gw, h: gh, color: color(0.12, 0.14, 0.18, 1))
        h.rect(x: gx, y: gy, w: gw * frac, h: gh, color: isRetro ? fuelCol * blink : glow(fuelCol, 1.4 * blink))
        for k in 1..<10 { h.rect(x: gx + gw * Float(k) / 10 - 0.5 * s, y: gy, w: 1 * s, h: gh, color: RGBA(0, 0, 0, 0.5)) }
        h.text("FUEL", x: gx - 52 * s, y: 6 * s, size: 13 * s, style: .body, align: .right, color: grey, tracking: 2 * s)
        h.text(String(format: "%3d%%", Int(fuel.rounded())), x: gx - 8 * s, y: 6 * s, size: 13 * s, style: .mono,
               align: .right, color: fuelCol * blink)

        if let bn = banner { drawBanner(bn, into: &h, W: W, H: H, s: s) }

        if g.phase == .gameOver {
            let a = Float(min(1, g.phaseTime))
            h.glowText("GAME OVER", x: W / 2, y: H / 2, size: 72 * s, style: .display, color: color(1, 0.35, 0.2) * a, glowStrength: 0.8,
                       tracking: 10 * s)
            h.text("FINAL SCORE  \(g.score)", x: W / 2, y: H / 2 - 50 * s, size: 22 * s, style: .body, align: .center, color: bright * a,
                   tracking: 2 * s)
        }
    }

    private func drawBanner(_ bn: Banner, into h: inout SpriteBatch, W: Float, H: Float, s: Float) {
        let inT = Float(min(1, bn.time * 4)), outT = Float(min(1, (bn.duration - bn.time) * 3))
        let a = min(inT, outT)
        let y = H * 0.7
        h.segment("vignetteBar", from: SIMD2(W * 0.2, y - 18 * s), to: SIMD2(W * 0.8, y - 18 * s), thickness: 1.2 * s,
                  color: glow(bn.tint, 0.8 * a))
        h.glowText(bn.title, x: W / 2, y: y, size: 34 * s, style: .display, color: bn.tint * a, glowStrength: 0.5, tracking: 4 * s)
        if !bn.subtitle.isEmpty {
            h.text(bn.subtitle, x: W / 2, y: y - 44 * s, size: 19 * s, style: .body, align: .center, color: color(0.85, 0.9, 1) * a,
                   tracking: 1 * s)
        }
    }

    /// The pause screen: no menu, the keys are on the strip.
    private func drawPaused(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        h.rect(x: 0, y: 24 * s, w: W, h: H - 68 * s, color: RGBA(0, 0, 0, 0.6))
        h.glowText("PAUSED", x: W / 2, y: H * 0.56, size: 56 * s, style: .display, color: color(1, 0.92, 0.8), glowStrength: 0.5,
                   tracking: 10 * s)
        switch controllerSession.pauseBanner {
        case .disconnected:
            h.text("CONTROLLER DISCONNECTED", x: W / 2, y: H * 0.49, size: 18 * s, style: .mono, align: .center, color: color(1.0, 0.38, 0.24))
            h.text("RECONNECT OR PRESS SPACE / F1 FOR KEYS", x: W / 2, y: H * 0.44, size: 14 * s, style: .body, align: .center, color: color(0.92, 0.96, 1))
        case .reconnected:
            h.text("CONTROLLER RECONNECTED", x: W / 2, y: H * 0.49, size: 18 * s, style: .mono, align: .center, color: color(0.45, 0.96, 0.44))
            h.text("F1, F2, ESC OR OPTIONS TO RESUME", x: W / 2, y: H * 0.44, size: 14 * s, style: .body, align: .center, color: color(0.92, 0.96, 1))
        case .none:
            h.text("F2 OR ESC TO CARRY ON", x: W / 2, y: H * 0.46, size: 15 * s, style: .body, align: .center, color: color(0.84, 0.84, 0.92), tracking: 1.5 * s)
        }
        h.text("F11 TO END GAME (RETURN TO TITLE)", x: W / 2, y: H * 0.39, size: 14 * s, style: .mono, align: .center, color: color(1, 0.85, 0.45))
        h.text("F8: \(controllerSession.statusText(showNoController: false))", x: W / 2, y: H * 0.34, size: 14 * s, style: .mono, align: .center, color: color(0.37, 0.82, 1.0))
    }

    // MARK: Title page

    private func drawTitle(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        let t = Float(time)
        // The F5-F7 pages have a solid background of their own, so the course doesn't show through.
        h.rect(x: 0, y: 24 * s, w: W, h: H - 68 * s, color: page == .none ? RGBA(0, 0, 0, 0.3) : color(0.02, 0.016, 0.03))
        drawScoreLine(into: &h, W: W, H: H)
        drawBottomBand(into: &h, W: W, H: H)
        switch page {
        case .scores: drawScoresPage(into: &h, W: W, H: H); return
        case .controls: drawControlsPage(into: &h, W: W, H: H); return
        case .briefing: drawBriefingPage(into: &h, W: W, H: H); return
        case .none: break
        }

        let logoW = min(W * 0.62, 620 * s), logoH = logoW * 260 / 1100
        let ly = H * 0.68
        if !isRetro { h.sprite("dot", x: W / 2, y: ly, w: logoW * 1.4, h: logoH * 1.6, color: glow(color(1, 0.45, 0.15), 0.2)) }
        if isRetro {
            let y = BBCTitle.yellow, r = BBCTitle.red
            // The block letters on their own black, so the stars don't show between them.
            TitlePanel.bbcTitle("ROCKET RAID", into: &h, cx: W / 2, cy: ly, width: logoW, maxPixel: 13 * s, scale: s)
            BBCTitle.draw("ROCKET RAID", into: &h, cx: W / 2, cy: ly, width: logoW, maxPixel: 13 * s, rows: [y, y, y, y, r, r, r, r])
        } else {
            h.sprite("logo", x: W / 2, y: ly, w: logoW, h: logoH)
        }
        // Each line of text on its own translucent black, so the ground and targets don't run through it.
        let textStyle: FontStyle = isRetro ? .mono : .body
        let tag = "LOW-LEVEL STRIKE  ·  SIX SECTORS  ·  ONE TARGET", tagY = ly - logoH * 0.62
        TitlePanel.line(into: &h, cx: W / 2, y: tagY, width: h.textWidth(tag, size: 17 * s, style: textStyle, tracking: 5 * s), size: 17 * s, scale: s, style: panel)
        h.text(tag, x: W / 2, y: tagY, size: 17 * s, style: textStyle, align: .center, color: color(0.95, 0.82, 0.7), tracking: 5 * s)

        // A strike craft making a pass over the logo
        let span = W + 200 * s
        let px = fmodf(t * 160 * s, span) - 100 * s
        let py = ly + logoH * 0.66 + sinf(t * 1.5) * 8 * s
        h.segment("bolt", from: SIMD2(px - 30 * s, py), to: SIMD2(px - 70 * s, py), thickness: 10 * s,
                  color: glow(color(0.6, 0.85, 1), isRetro ? 1.0 : 2))
        h.sprite(isRetro ? "retroShip" : "ship", x: px, y: py, w: 72 * s, h: 36 * s, rotation: sinf(t * 1.5) * 0.05)
        if !isRetro {
            h.sprite("shipLights", x: px, y: py, w: 72 * s, h: 36 * s, rotation: sinf(t * 1.5) * 0.05, color: glow(color(0.5, 0.85, 1), 1.2))
        }

        let blink: Float = Int(time * 2) % 2 == 0 ? 1 : 0.55
        let press = controllerSession.isMouseActive ? "PRESS SPACE, F1 OR CLICK TO PLAY" : "PRESS SPACE OR F1 TO PLAY"
        let pressStyle: FontStyle = isRetro ? .mono : .display
        TitlePanel.line(into: &h, cx: W / 2, y: H * 0.31, width: h.textWidth(press, size: 25 * s, style: pressStyle, tracking: 3 * s), size: 25 * s, scale: s, style: panel)
        h.glowText(press, x: W / 2, y: H * 0.31, size: 25 * s, style: pressStyle, color: gold * blink,
                   glowStrength: isRetro ? 0 : 0.3, tracking: 3 * s)
        let shown = min(scores.entries.count, 3)
        if shown > 0 { TitlePanel.rows(into: &h, cx: W / 2, first: H * 0.23, last: H * 0.23 - Float(shown - 1) * 26 * s, width: 268 * s, scale: s, style: panel) }
        for (i, e) in scores.entries.prefix(3).enumerated() {
            let y = H * 0.23 - Float(i) * 26 * s
            let c = lastPlacedRank == i ? gold : ink
            h.text("\(i + 1).", x: W / 2 - 110 * s, y: y, size: 18 * s, style: .mono, color: labelBlue)
            h.text(e.initials, x: W / 2 - 70 * s, y: y, size: 18 * s, style: .mono, color: c)
            h.text("\(e.score)", x: W / 2 + 110 * s, y: y, size: 18 * s, style: .mono, align: .right, color: c)
        }
        let hint = "F5 HIGH SCORES   ·   F6 CONTROLS   ·   F7 BRIEFING"
        TitlePanel.line(into: &h, cx: W / 2, y: H * 0.07, width: h.textWidth(hint, size: 14 * s, style: textStyle, tracking: 1 * s), size: 14 * s, scale: s, style: panel)
        h.text(hint, x: W / 2, y: H * 0.07, size: 14 * s, style: textStyle, align: .center,
               color: grey, tracking: 1 * s)
    }

    /// Behind title text: 70% black in Hi-Res; solid black in the BBC Micro picture, whose field is already
    /// black, so the ground and stars stop cleanly at the panel's edge.
    private var panel: TitlePanel.Style { .standard(bbc: isRetro) }

    private func pageHeading(_ title: String, into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        h.glowText(title, x: W / 2, y: H * 0.80, size: 40 * s, style: .display, color: gold, glowStrength: isRetro ? 0 : 0.4,
                   tracking: 6 * s)
    }

    private func pageFooter(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        h.text("ESC TO CLOSE   ·   SPACE TO PLAY", x: W / 2, y: H * 0.07, size: 14 * s, style: .body, align: .center,
               color: grey, tracking: 1 * s)
    }

    /// F5: the whole high-score table.
    private func drawScoresPage(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        pageHeading("HIGH SCORES", into: &h, W: W, H: H)
        let top = H * 0.70
        h.text("NAME", x: W / 2 - 150 * s, y: top, size: 14 * s, style: .body, color: grey, tracking: 2 * s)
        h.text("SCORE", x: W / 2 + 70 * s, y: top, size: 14 * s, style: .body, align: .right, color: grey, tracking: 2 * s)
        h.text("MISSION", x: W / 2 + 190 * s, y: top, size: 14 * s, style: .body, align: .right, color: grey, tracking: 2 * s)
        for (i, e) in scores.entries.prefix(8).enumerated() {
            let y = top - 44 * s - Float(i) * 40 * s
            let c = lastPlacedRank == i ? gold : ink
            h.text("\(i + 1).", x: W / 2 - 200 * s, y: y, size: 22 * s, style: .mono, color: labelBlue)
            h.text(e.initials, x: W / 2 - 150 * s, y: y, size: 22 * s, style: .mono, color: c)
            h.text("\(e.score)", x: W / 2 + 70 * s, y: y, size: 22 * s, style: .mono, align: .right, color: c)
            h.text("\(e.planet)", x: W / 2 + 190 * s, y: y, size: 22 * s, style: .mono, align: .right, color: grey)
        }
        pageFooter(into: &h, W: W, H: H)
    }

    /// F6: the keyboard, mouse and controller.
    private func drawControlsPage(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        pageHeading("CONTROLS", into: &h, W: W, H: H)
        let groups: [(String, [(String, String)])] = [
            ("KEYBOARD", [("Fly", "← → ↑ ↓  or  W A S D"), ("Fire", "Space  Return  J  Ctrl"), ("Bomb", "Shift  Z  X  B  K"),
                          ("Pause", "F2  Esc  P")]),
            ("MOUSE / TRACKPAD", [("Fly", "The ship follows the pointer"), ("Fire", "Click and hold"),
                                  ("Bomb", "Right click  /  two-finger click  /  Force Click")]),
            ("CONTROLLER", [("Fly", "Left stick or D-pad"), ("Fire", "Right trigger, A / ✕ or RB / R1"),
                            ("Bomb", "Left trigger, X / □, LB / L1 or B / ○"), ("Pause", "Menu / Options")]),
        ]
        var y = H * 0.70
        for (heading, rows) in groups {
            h.text(heading, x: W / 2, y: y, size: 16 * s, style: .display, align: .center, color: labelBlue, tracking: 3 * s)
            y -= 28 * s
            for r in rows {
                h.text(r.0.uppercased(), x: W / 2 - 20 * s, y: y, size: 14 * s, style: .body, align: .right, color: color(0.62, 0.72, 0.82),
                       tracking: 2 * s)
                h.text(r.1, x: W / 2, y: y, size: 16 * s, style: .body, color: color(0.92, 0.96, 1))
                y -= 24 * s
            }
            y -= 18 * s
        }
        h.text("F8 CHOOSES KEYS, MOUSE OR JOYSTICK   ·   NOW: \(controllerSession.statusText(showNoController: true))", x: W / 2, y: H * 0.105, size: 15 * s, style: .body,
               align: .center, color: color(1, 0.85, 0.45), tracking: 1.5 * s)
        pageFooter(into: &h, W: W, H: H)
    }

    /// F7: the mission, and what each target is worth.
    private func drawBriefingPage(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        pageHeading("BRIEFING", into: &h, W: W, H: H)
        let lines = [
            "Fly low through six hostile sectors and destroy the command core at the end.",
            "Your fuel burns away all the time: bomb or shoot fuel depots to top it up.",
            "Rockets launch as you pass. Drones hunt in packs. Meteors cannot be destroyed.",
        ]
        for (i, l) in lines.enumerated() {
            h.text(l, x: W / 2, y: H * 0.71 - Float(i) * 24 * s, size: 16 * s, style: .body, align: .center, color: color(0.86, 0.88, 0.95))
        }
        let k = 1.1 * s
        let rows: [(String, String, String, Float, Float)] = [
            ("Rocket", "50 / 80 IN FLIGHT", "rocket", 14, 35),
            ("Fuel depot", "150", "depot", 60, 30),
            ("Drone", "100", "drone", 34, 25.5),
            ("Radar", "100 - 300", "beacon", 30, 40),
            ("Command core", "1000 +", "core", 60, 48),
        ]
        for (i, r) in rows.enumerated() {
            let y = H * 0.52 - Float(i) * 54 * s
            let sprite = isRetro ? "retro" + r.2.prefix(1).uppercased() + r.2.dropFirst() : r.2
            h.sprite(sprite, x: W / 2 - 170 * s, y: y + 6 * s, w: r.3 * k, h: r.4 * k)
            h.text(r.0, x: W / 2 - 110 * s, y: y, size: 20 * s, style: .body, color: color(0.90, 0.95, 1))
            h.text(r.1, x: W / 2 + 200 * s, y: y, size: 20 * s, style: .mono, align: .right, color: gold)
        }
        h.text("An extra ship every \(Game.extraLifeEvery.formatted()) points.", x: W / 2, y: H * 0.14, size: 16 * s, style: .body,
               align: .center, color: color(0.72, 0.82, 0.90))
        pageFooter(into: &h, W: W, H: H)
    }

    private func drawInitials(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = H / 768
        h.rect(x: 0, y: 24 * s, w: W, h: H - 68 * s, color: RGBA(0, 0, 0, 0.5))
        drawScoreLine(into: &h, W: W, H: H)
        drawBottomBand(into: &h, W: W, H: H)
        h.glowText("NEW HIGH SCORE", x: W / 2, y: H * 0.68, size: 52 * s, style: .display, color: color(1, 0.85, 0.35),
                   glowStrength: 0.6, tracking: 8 * s)
        h.text("\(game?.score ?? 0)", x: W / 2, y: H * 0.6, size: 34 * s, style: .mono, align: .center, color: color(1, 1, 1))
        for i in 0..<3 {
            let x = W / 2 + Float(i - 1) * 80 * s
            let sel = i == initialsCursor
            let pulse: Float = sel ? 0.7 + 0.3 * sinf(Float(time) * 8) : 0.4
            h.rect(x: x - 30 * s, y: H * 0.42 - 14 * s, w: 60 * s, h: 4 * s, color: glow(color(1, 0.6, 0.25), 1.5 * pulse))
            h.glowText(String(initials[i]), x: x, y: H * 0.42, size: 64 * s, style: .display, color: sel ? color(1, 1, 1) : color(0.7, 0.75, 0.85),
                       glowStrength: sel ? 0.5 : 0.1)
        }
        h.text("Type your initials, or use ↑ ↓ ← →.  Return to save.", x: W / 2, y: H * 0.3, size: 18 * s, style: .body,
               align: .center, color: color(0.75, 0.8, 0.9))
    }


    // MARK: Screenshot harness hooks

    var currentGame: Game? { game }

    func debugPump(input state: InputState, seconds: Double) {
        guard let g = game else { return }
        var t = 0.0
        while t < seconds {
            g.step(state, dt: fixedStep)
            handle(g.drainEvents())
            continuousEffects(g, dt: fixedStep)
            effects.update(dt: Float(fixedStep))
            time += fixedStep
            t += fixedStep
        }
        followCamera(g, dt: 1)
        fade = 1
    }

    func debugSetScreen(_ s: Screen) { screen = s }
    func debugSetView(_ size: CGSize, pixelHeight: CGFloat) {
        viewPoints = size
        self.pixelHeight = Float(pixelHeight)
        game?.viewHalfWidth = viewHalfWidth
    }
    func debugAdvanceTitle(_ seconds: Double) {
        var t = 0.0
        while t < seconds { update(dt: 1.0 / 60, viewPoints: viewPoints, pixelHeight: CGFloat(pixelHeight)); t += 1.0 / 60 }
    }
}
