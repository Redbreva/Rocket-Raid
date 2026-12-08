import AppKit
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
final class GameScene {
    enum Screen { case title, playing, paused, initials }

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

    // Camera (world units). The full course height is always on screen.
    private var cam = SIMD2<Float>(0, 380)
    private let viewWorldHeight: Float = 600
    private var viewPoints = CGSize(width: 1440, height: 900)
    private var pixelHeight: Float = 1800
    private var titleX = 0.0

    // UI state
    private var menuIndex = 0
    private var menuRects: [CGRect] = []
    private var banner: Banner?
    private var fade: Float = 0
    private var gameOverTime = 0.0
    private var initials: [Character] = ["A", "A", "A"]
    private var initialsCursor = 0
    private var lastPlacedRank: Int?
    private var lastMouse: CGPoint?
    private var muted = false
    private var trailClock = 0.0

    init(renderer: Renderer, audio: AudioEngine, input: InputManager) {
        self.renderer = renderer
        self.atlas = renderer.atlas
        self.audio = audio
        self.input = input
        course = Course()
        renderer.setCourse(course)
        effects.course = course
        titleX = 900
        audio.startSong(Song.title, loop: true)
    }

    private var viewHalfWidth: Double {
        Double(viewWorldHeight / 2) * Double(viewPoints.width / max(1, viewPoints.height))
    }

    // MARK: Screens

    func startGame(at sector: Int = 0) {
        let g = Game(seed: UInt64(Date().timeIntervalSince1970), course: course, startSector: sector)
        g.viewHalfWidth = viewHalfWidth
        game = g
        screen = .playing
        effects.reset()
        fade = 0
        audio.startSong(nil, loop: false)
        audio.thrustLevel = 0.35
        handle(g.drainEvents())
        menuIndex = 0
    }

    private func returnToTitle() {
        game = nil
        screen = .title
        audio.thrustLevel = 0
        audio.alarmOn = false
        effects.reset()
        audio.startSong(Song.title, loop: true)
        menuIndex = 0
        fade = 0
    }

    func pauseIfPlaying() {
        if screen == .playing {
            screen = .paused
            menuIndex = 0
            input.clearAll()
        }
    }

    func toggleMute() {
        muted.toggle()
        audio.masterMuted = muted
    }

    func cycleDisplayMode() {
        displayMode = DisplayMode(rawValue: (displayMode.rawValue + 1) % DisplayMode.allCases.count) ?? .modern
        banner = Banner(title: displayMode.title, subtitle: "Display mode", time: 0, duration: 1.6, tint: color(0.7, 0.9, 1))
    }

    // MARK: Update

    func update(dt rawDt: Double, viewPoints: CGSize, pixelHeight: CGFloat) {
        let dt = min(rawDt, 0.1)
        self.viewPoints = viewPoints
        self.pixelHeight = Float(pixelHeight)
        time += dt
        fade = min(1, fade + Float(dt) * 1.6)
        game?.viewHalfWidth = viewHalfWidth

        if input.wasPressed(InputManager.K.m) { toggleMute() }
        if input.wasPressed(InputManager.K.g) { cycleDisplayMode() }
        if input.wasPressed(InputManager.K.f) { host?.toggleFullscreen() }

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

    private func hoverMenu() {
        if let m = input.mousePoint, m != lastMouse {
            lastMouse = m
            if let i = menuRects.firstIndex(where: { $0.contains(m) }), i != menuIndex {
                menuIndex = i
                audio.menuMove()
            }
        }
    }

    private func titleItems() -> [String] {
        ["LAUNCH", "DISPLAY  \(displayMode.title)", "SOUND  \(muted ? "OFF" : "ON")", "QUIT"]
    }

    private func updateTitle(_ dt: Double) {
        titleX += 110 * dt
        if titleX > course.length - 400 { titleX = 900 }
        cam = SIMD2(Float(titleX), 330)
        hoverMenu()
        let m = input.menu()
        let items = titleItems()
        if m.up { menuIndex = (menuIndex + items.count - 1) % items.count; audio.menuMove() }
        if m.down { menuIndex = (menuIndex + 1) % items.count; audio.menuMove() }
        if m.confirm {
            if input.lastDevice == .mouse, let mp = input.mousePoint, !menuRects.isEmpty, !menuRects.contains(where: { $0.contains(mp) }) {
                audio.menuSelect()
                startGame()
                return
            }
            audio.menuSelect()
            switch menuIndex {
            case 0: startGame()
            case 1: cycleDisplayMode()
            case 2: toggleMute()
            default: host?.quitApp()
            }
        }
    }

    private func pauseItems() -> [String] {
        ["RESUME", "DISPLAY  \(displayMode.title)", "SOUND  \(muted ? "OFF" : "ON")", "ABANDON RAID"]
    }

    private func updatePaused(_ dt: Double) {
        audio.thrustLevel = 0
        audio.alarmOn = false
        hoverMenu()
        let m = input.menu()
        let items = pauseItems()
        if m.pause || m.back { screen = .playing; return }
        if m.up { menuIndex = (menuIndex + items.count - 1) % items.count; audio.menuMove() }
        if m.down { menuIndex = (menuIndex + 1) % items.count; audio.menuMove() }
        if m.confirm {
            audio.menuSelect()
            switch menuIndex {
            case 0: screen = .playing
            case 1: cycleDisplayMode()
            case 2: toggleMute()
            default:
                if let g = game, scores.qualifies(g.score) { beginInitials() } else { returnToTitle() }
            }
        }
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
            menuIndex = 0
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
        let half = viewWorldHeight / 2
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
                    Double(cam.y) + (Double(p.y) - Double(viewPoints.height) / 2) * scale)
    }

    // MARK: Events

    private func pan(_ p: Vec2) -> Double {
        Double(max(-0.8, min(0.8, (Float(p.x) - cam.x) / (viewWorldHeight * 0.9))))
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
        let c = cam + shakeOff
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
            drawMenuPanel(title: "PAUSED", items: pauseItems(), into: &hud, W: W, H: H)
        case .initials: drawInitials(into: &hud, W: W, H: H)
        }
        if input.lastDevice == .mouse, let m = input.mousePoint {
            let size: Float = screen == .playing ? 26 : 20
            hud.sprite("reticle", x: Float(m.x), y: Float(m.y), w: size, h: size, color: glow(color(0.6, 0.95, 1), 1.1))
        }
        frame.world = world.items
        frame.hud = hud.items
        let bloomAmt: Float = displayMode == .micro ? 0.0 : (displayMode == .crt ? 0.25 : 0.85)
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

    private func drawHUD(_ g: Game, into h: inout SpriteBatch, W: Float, H: Float) {
        let s = max(0.65, min(1.6, H / 900))
        let pal = SectorPalette.all[g.sectorIndex]
        let top = H - 22 * s
        let label = color(0.62, 0.72, 0.85)
        let bright = color(0.95, 0.97, 1)

        h.rect(x: 0, y: H - 76 * s, w: W, h: 76 * s, color: RGBA(0, 0, 0, 0.4))
        h.segment("vignetteBar", from: SIMD2(0, H - 76 * s), to: SIMD2(W, H - 76 * s), thickness: 1.5 * s, color: glow(pal.edge, 0.6))

        h.text("SCORE", x: 28 * s, y: top - 8 * s, size: 13 * s, style: .body, color: label, tracking: 2 * s)
        h.glowText(String(format: "%07d", g.score), x: 28 * s, y: top - 40 * s, size: 30 * s, style: .mono, align: .left,
                   color: bright, glowStrength: 0.25)

        // Sector progress strip
        let segW = 84 * s, gap = 6 * s
        let total = segW * 6 + gap * 5
        let x0 = W / 2 - total / 2
        let barY = top - 34 * s
        for i in 0..<6 {
            let x = x0 + Float(i) * (segW + gap)
            let kind = SectorKind(rawValue: i)!
            let col = SectorPalette.all[i].edge
            h.rect(x: x, y: barY, w: segW, h: 8 * s, color: color(0.12, 0.14, 0.18, 0.9))
            var fillFrac: Float = 0
            if i < g.sectorIndex { fillFrac = 1 } else if i == g.sectorIndex { fillFrac = Float(g.sectorProgress) }
            if fillFrac > 0 {
                h.rect(x: x, y: barY, w: segW * fillFrac, h: 8 * s, color: glow(col, i == g.sectorIndex ? 1.5 : 0.6))
            }
            let short = String(kind.name.split(separator: " ").first ?? "")
            h.text(short, x: x + segW / 2, y: barY + 14 * s, size: 11 * s, style: .body, align: .center,
                   color: i == g.sectorIndex ? col : color(0.45, 0.5, 0.6), tracking: 1 * s)
        }
        h.text("SECTOR \(g.sectorIndex + 1)  ·  MISSION \(g.missions + 1)", x: W / 2, y: barY - 18 * s, size: 12 * s, style: .body,
               align: .center, color: label, tracking: 2 * s)

        let shipHudName = displayMode == .modern ? "ship" : "retroShip"
        h.text("SHIPS", x: W - 28 * s, y: top - 8 * s, size: 13 * s, style: .body, align: .right, color: label, tracking: 2 * s)
        for i in 0..<min(g.lives, 8) {
            h.sprite(shipHudName, x: W - 50 * s - Float(i) * 44 * s, y: top - 26 * s, w: 38 * s, h: 19 * s)
        }

        // Fuel
        let fuel = Float(g.fuel)
        let frac = fuel / Float(Game.maxFuel)
        let gw = 220 * s, gh = 9 * s
        let gx = W - 28 * s - gw, gy = top - 50 * s
        let low = fuel < 25
        let fuelCol = fuel > 50 ? color(0.3, 1, 0.6) : (low ? color(1, 0.2, 0.1) : color(1, 0.7, 0.15))
        let blink: Float = low ? (Int(time * 4) % 2 == 0 ? 1 : 0.35) : 1
        h.rect(x: gx - 3 * s, y: gy - 3 * s, w: gw + 6 * s, h: gh + 6 * s, color: RGBA(0, 0, 0, 0.55))
        h.rect(x: gx, y: gy, w: gw, h: gh, color: color(0.15, 0.18, 0.22, 0.9))
        h.rect(x: gx, y: gy, w: gw * frac, h: gh, color: glow(fuelCol, 1.4 * blink))
        for k in 1..<10 { h.rect(x: gx + gw * Float(k) / 10 - 0.5 * s, y: gy, w: 1 * s, h: gh, color: RGBA(0, 0, 0, 0.5)) }
        h.text("FUEL", x: gx - 58 * s, y: gy - 1 * s, size: 13 * s, style: .body, align: .right, color: label, tracking: 2 * s)
        h.text(String(format: "%3d%%", Int(fuel.rounded())), x: gx - 10 * s, y: gy - 1 * s, size: 13 * s, style: .mono,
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

    // MARK: Menus

    private func drawMenuPanel(title: String, items: [String], into h: inout SpriteBatch, W: Float, H: Float) {
        let s = max(0.65, min(1.6, H / 900))
        h.rect(x: 0, y: 0, w: W, h: H, color: RGBA(0, 0, 0, 0.55))
        h.glowText(title, x: W / 2, y: H * 0.64, size: 56 * s, style: .display, color: color(1, 0.92, 0.8), glowStrength: 0.5,
                   tracking: 10 * s)
        drawMenuItems(items, into: &h, W: W, topY: H * 0.52, s: s)
    }

    private func drawMenuItems(_ items: [String], into h: inout SpriteBatch, W: Float, topY: Float, s: Float) {
        menuRects = []
        for (i, item) in items.enumerated() {
            let y = topY - Float(i) * 44 * s
            let sel = i == menuIndex
            let tw = h.textWidth(item, size: 24 * s, style: .display, tracking: 3 * s)
            menuRects.append(CGRect(x: CGFloat(W / 2 - tw / 2 - 30 * s), y: CGFloat(y - 12 * s), width: CGFloat(tw + 60 * s),
                                    height: CGFloat(40 * s)))
            if sel {
                let pulse = 0.75 + 0.25 * sinf(Float(time) * 6)
                h.segment("vignetteBar", from: SIMD2(W / 2 - tw / 2 - 60 * s, y + 9 * s), to: SIMD2(W / 2 + tw / 2 + 60 * s, y + 9 * s),
                          thickness: 34 * s, color: glow(color(1, 0.5, 0.2), 0.35 * pulse))
                h.text("›", x: W / 2 - tw / 2 - 24 * s, y: y, size: 24 * s, style: .display, align: .center, color: color(1, 0.7, 0.35))
            }
            h.text(item, x: W / 2, y: y, size: 24 * s, style: .display, align: .center,
                   color: sel ? color(1, 1, 1) : color(0.62, 0.62, 0.7), tracking: 3 * s)
        }
    }

    private func drawTitle(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = max(0.65, min(1.6, H / 900))
        let t = Float(time)
        h.rect(x: 0, y: 0, w: W, h: H, color: RGBA(0, 0, 0, 0.3))

        let logoW = min(W * 0.62, 820 * s), logoH = logoW * 260 / 1100
        let ly = H * 0.74
        h.sprite("dot", x: W / 2, y: ly, w: logoW * 1.4, h: logoH * 1.6, color: glow(color(1, 0.45, 0.15), 0.2))
        h.sprite("logo", x: W / 2, y: ly, w: logoW, h: logoH)
        h.text("LOW-LEVEL STRIKE  ·  SIX SECTORS  ·  ONE TARGET", x: W / 2, y: ly - logoH * 0.62, size: 17 * s, style: .body,
               align: .center, color: color(0.95, 0.82, 0.7), tracking: 5 * s)

        // A strike craft making a pass over the logo
        let retro = displayMode != .modern
        let span = W + 200 * s
        let px = fmodf(t * 160 * s, span) - 100 * s
        let py = ly + logoH * 0.66 + sinf(t * 1.5) * 8 * s
        h.segment("bolt", from: SIMD2(px - 30 * s, py), to: SIMD2(px - 70 * s, py), thickness: 10 * s,
                  color: glow(color(0.6, 0.85, 1), retro ? 1.0 : 2))
        h.sprite(retro ? "retroShip" : "ship", x: px, y: py, w: 72 * s, h: 36 * s, rotation: sinf(t * 1.5) * 0.05)
        if !retro {
            h.sprite("shipLights", x: px, y: py, w: 72 * s, h: 36 * s, rotation: sinf(t * 1.5) * 0.05, color: glow(color(0.5, 0.85, 1), 1.2))
        }

        drawMenuItems(titleItems(), into: &h, W: W, topY: H * 0.44, s: s)

        let panel = Int(time / 9) % 3
        let py2 = H * 0.2
        if panel == 2 {
            h.text("TOP PILOTS", x: W / 2, y: py2 + 30 * s, size: 18 * s, style: .display, align: .center, color: color(1, 0.8, 0.35),
                   tracking: 5 * s)
            for (i, e) in scores.entries.prefix(4).enumerated() {
                let y = py2 - Float(i) * 24 * s
                let c = (lastPlacedRank == i) ? color(1, 0.9, 0.4) : color(0.8, 0.86, 0.95)
                h.text("\(i + 1).  \(e.initials)", x: W / 2 - 150 * s, y: y, size: 18 * s, style: .mono, color: c)
                h.text("\(e.score)", x: W / 2 + 90 * s, y: y, size: 18 * s, style: .mono, align: .right, color: c)
                h.text("M\(e.planet)", x: W / 2 + 150 * s, y: y, size: 18 * s, style: .mono, align: .right, color: c * 0.7)
            }
        } else if panel == 1 {
            let lines = [
                "Fly low through six hostile sectors and destroy the command core at the end.",
                "Your fuel burns away constantly. Bomb or shoot fuel depots to top it up.",
                "Rockets launch as you pass. Drones hunt in packs. Meteors cannot be destroyed.",
                "Rockets 50 / 80 airborne  ·  Depots 150  ·  Drones 100  ·  Radar 100–300"
            ]
            h.text("BRIEFING", x: W / 2, y: py2 + 30 * s, size: 18 * s, style: .display, align: .center, color: color(1, 0.6, 0.25),
                   tracking: 5 * s)
            for (i, l) in lines.enumerated() {
                h.text(l, x: W / 2, y: py2 - Float(i) * 24 * s, size: 17 * s, style: .body, align: .center, color: color(0.86, 0.88, 0.95))
            }
        } else {
            drawControls(into: &h, W: W, y: py2 + 30 * s, s: s)
        }
        h.text("M  mute    G  display mode    F  full screen    Esc  pause", x: W / 2, y: 22 * s, size: 14 * s, style: .body,
               align: .center, color: color(0.5, 0.52, 0.62), tracking: 1 * s)
        h.text("v1.2", x: W - 20 * s, y: 22 * s, size: 13 * s, style: .mono, align: .right, color: color(0.4, 0.4, 0.5))
    }

    private func drawControls(into h: inout SpriteBatch, W: Float, y: Float, s: Float) {
        let rows: [(String, String)]
        let heading: String
        switch input.lastDevice {
        case .playstation:
            heading = "DUALSENSE"
            rows = [("Fly", "Left stick  or  D-pad"), ("Fire", "R2  or  ✕  or  R1"), ("Bomb", "L2  or  □  or  L1  or  ○"), ("Pause", "Options")]
        case .xbox:
            heading = "XBOX CONTROLLER"
            rows = [("Fly", "Left stick  or  D-pad"), ("Fire", "RT  or  A  or  RB"), ("Bomb", "LT  or  X  or  LB  or  B"), ("Pause", "Menu")]
        case .gamepad:
            heading = "CONTROLLER"
            rows = [("Fly", "Left stick"), ("Fire", "Right trigger  or  A"), ("Bomb", "Left trigger  or  X"), ("Pause", "Menu")]
        case .mouse:
            heading = "MOUSE / TRACKPAD"
            rows = [("Fly", "The ship follows the pointer"), ("Fire", "Click and hold"),
                    ("Bomb", "Right click  /  two-finger click  /  Force Click"), ("Pause", "Esc")]
        case .keyboard:
            heading = "KEYBOARD"
            rows = [("Fly", "← → ↑ ↓    or    W A S D"), ("Fire", "Space    or    Return / J"), ("Bomb", "Shift    or    Z / X / B"),
                    ("Pause", "Esc / P")]
        }
        h.text(heading, x: W / 2, y: y, size: 18 * s, style: .display, align: .center, color: color(1, 0.6, 0.25), tracking: 5 * s)
        for (i, r) in rows.enumerated() {
            let yy = y - 30 * s - Float(i) * 23 * s
            h.text(r.0.uppercased(), x: W / 2 - 16 * s, y: yy, size: 15 * s, style: .body, align: .right, color: color(0.6, 0.65, 0.78),
                   tracking: 1.5 * s)
            h.text(r.1, x: W / 2 + 16 * s, y: yy, size: 16 * s, style: .body, color: color(0.92, 0.94, 1))
        }
    }

    private func drawInitials(into h: inout SpriteBatch, W: Float, H: Float) {
        let s = max(0.65, min(1.6, H / 900))
        h.rect(x: 0, y: 0, w: W, h: H, color: RGBA(0, 0, 0, 0.5))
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
