import Foundation

// MARK: - Input

public struct InputState: Sendable {
    /// Stick/keys, each axis -1...1.
    public var move: Vec2 = .zero
    /// When set, the ship flies towards this world point (mouse / trackpad).
    public var target: Vec2?
    public var fire = false
    public var bomb = false

    public init(move: Vec2 = .zero, target: Vec2? = nil, fire: Bool = false, bomb: Bool = false) {
        self.move = move
        self.target = target
        self.fire = fire
        self.bomb = bomb
    }

    /// Shapes an analogue thumbstick vector (-1...1 per axis) with a small radial deadzone
    /// and a progressive non-linear response curve: fine precision for small deflections,
    /// ramping smoothly up to full authority at full stick (extra gentle vertically).
    public static func shapeStick(_ raw: Vec2) -> Vec2 {
        let len = raw.length
        let dead = 0.10
        guard len > dead else { return .zero }
        let scaled = min(1.0, (len - dead) / (1.0 - dead))
        let sx = (raw.x / len) * scaled
        let sy = (raw.y / len) * scaled
        let cx = (sx >= 0 ? 1.0 : -1.0) * (0.30 * abs(sx) + 0.70 * pow(abs(sx), 2.0))
        let cy = (sy >= 0 ? 1.0 : -1.0) * (0.22 * abs(sy) + 0.78 * pow(abs(sy), 2.5))
        return Vec2(cx, cy)
    }
}

// MARK: - Entities

public struct Ship: Sendable {
    public var position: Vec2
    public var velocity: Vec2 = .zero
    public var alive = true
    /// -1...1 pitch for drawing.
    public var pitch: Double = 0
    public var fireCooldown: Double = 0
    public var bombCooldown: Double = 0

    public var hullPoints: [Vec2] {
        [position + Vec2(19, -1), position + Vec2(6, 5), position + Vec2(-10, 7), position + Vec2(-16, 2),
         position + Vec2(-15, -5), position + Vec2(4, -6)]
    }
    public var nose: Vec2 { position + Vec2(21, -1) }
    public var engine: Vec2 { position + Vec2(-18, 0) }
}

public enum RocketState: Sendable, Equatable { case waiting, flying }

public struct Rocket: Sendable {
    public var base: Vec2
    public var position: Vec2
    public var velocity: Vec2 = .zero
    public var state: RocketState = .waiting
    public var alive = true
    public var trigger: Double
    public var willLaunch: Bool
    public var flightTime: Double = 0
    /// Centre of the body for hit tests.
    public var center: Vec2 { position + Vec2(0, 17) }
}

public struct Depot: Sendable {
    public var base: Vec2
    public var alive = true
    public var center: Vec2 { base + Vec2(0, 14) }
}

public struct Beacon: Sendable {
    public var base: Vec2
    public var alive = true
    public var bonus: Int
    public var center: Vec2 { base + Vec2(0, 20) }
}

public struct Drone: Sendable {
    public var position: Vec2
    public var baseY: Double
    public var phase: Double
    public var speed: Double
    public var amplitude: Double
    public var alive = true
    public var homing: Bool
}

public struct Meteor: Sendable {
    public var position: Vec2
    public var velocity: Vec2
    public var radius: Double
    public var spin: Double
    public var angle: Double = 0
}

public struct CommandCore: Sendable {
    public var base: Vec2
    public var health: Int = 6
    public var alive = true
    public var hitFlash: Double = 0
    public var center: Vec2 { base + Vec2(0, 38) }
}

public struct Laser: Sendable {
    public var position: Vec2
    public var velocity: Vec2
    public var life: Double
}

public struct Bomb: Sendable {
    public var position: Vec2
    public var velocity: Vec2
}

public enum Phase: Sendable, Equatable {
    case playing, dying, missionComplete, gameOver
}

public enum GameEvent: Sendable {
    case laserFired(Vec2)
    case bombDropped(Vec2)
    case laserHitGround(Vec2, Vec2)
    case laserBlocked(Vec2)
    case bombExploded(Vec2)
    case rocketLaunched(Vec2)
    case destroyed(Vec2, SpawnKind, airborne: Bool)
    case droneDestroyed(Vec2)
    case coreHit(Vec2, Int)
    case coreDestroyed(Vec2)
    case targetMissed
    case shipDestroyed(Vec2)
    case fuelGained(Int)
    case fuelLow
    case sectorStarted(Int)
    case respawned
    case extraLife
    case gameOver
    case scored(Vec2, Int)
}

// MARK: - Game

public final class Game {
    public static let baseScroll: Double = 135
    public static let maxFuel: Double = 100
    public static let extraLifeEvery = 10_000

    public let course: Course
    public private(set) var phase: Phase = .playing
    public private(set) var phaseTime: Double = 0
    public private(set) var time: Double = 0
    public private(set) var scrollX: Double = 0
    public private(set) var loop = 0
    public private(set) var missions = 0
    public private(set) var score = 0
    public private(set) var lives = 3
    public private(set) var fuel = Game.maxFuel
    private var nextExtraLife = Game.extraLifeEvery
    public private(set) var ship: Ship
    public private(set) var rockets: [Rocket] = []
    public private(set) var depots: [Depot] = []
    public private(set) var beacons: [Beacon] = []
    public private(set) var drones: [Drone] = []
    public private(set) var meteors: [Meteor] = []
    public private(set) var core: CommandCore?
    public private(set) var lasers: [Laser] = []
    public private(set) var bombs: [Bomb] = []
    public private(set) var events: [GameEvent] = []
    public private(set) var sectorIndex = 0
    private var spawnClock: Double = 0
    private var fuelWarned = false
    private var rng: GameRNG

    /// Half the visible width in world units (set by the app from the window shape).
    public var viewHalfWidth: Double = 640

    public var scrollSpeed: Double { Game.baseScroll * (1 + 0.08 * Double(loop)) }
    public var currentSector: Sector { course.sectors[sectorIndex] }
    public var sectorProgress: Double {
        let s = currentSector
        return clamp((scrollX - s.startX) / (s.endX - s.startX), 0, 1)
    }

    public init(seed: UInt64 = 1982, course: Course? = nil, startSector: Int = 0) {
        self.course = course ?? Course()
        rng = GameRNG(seed: seed)
        ship = Ship(position: .zero)
        restart(atSector: startSector)
    }

    public func drainEvents() -> [GameEvent] {
        let e = events
        events.removeAll(keepingCapacity: true)
        return e
    }

    // MARK: Setup

    private func restart(atSector index: Int) {
        sectorIndex = index
        let s = course.sectors[index]
        scrollX = s.startX + viewHalfWidth * 0.55
        rebuildObjects(from: s.startX)
        lasers.removeAll()
        bombs.removeAll()
        drones.removeAll()
        meteors.removeAll()
        let x = scrollX - viewHalfWidth * 0.5
        let floorY = course.floorAt(x), ceil = course.ceilingAt(x)
        let y = min(max(floorY + 150, (floorY + min(ceil, 690)) / 2), 600)
        ship = Ship(position: Vec2(x, y))
        fuel = Game.maxFuel
        fuelWarned = false
        phase = .playing
        phaseTime = 0
        events.append(.sectorStarted(index))
    }

    private func rebuildObjects(from x: Double) {
        rockets.removeAll()
        depots.removeAll()
        beacons.removeAll()
        core = nil
        let launchChance = min(0.95, 0.55 + 0.12 * Double(loop))
        for s in course.spawns where s.position.x >= x {
            switch s.kind {
            case .rocket:
                let caverns = s.sector == SectorKind.caverns.rawValue
                rockets.append(Rocket(base: s.position, position: s.position, trigger: rng.range(60, 340),
                                      willLaunch: rng.chance(caverns ? min(0.95, launchChance + 0.15) : launchChance)))
            case .fuel:
                depots.append(Depot(base: s.position))
            case .beacon:
                beacons.append(Beacon(base: s.position, bonus: [100, 200, 300][Int(rng.next() % 3)]))
            case .core:
                core = CommandCore(base: s.position, health: 6 + 2 * loop)
            }
        }
    }

    // MARK: Step

    public func step(_ input: InputState, dt: Double) {
        time += dt
        phaseTime += dt
        switch phase {
        case .playing:
            scrollX += scrollSpeed * dt
            updateSector()
            updateShip(input, dt: dt)
            updateProjectiles(dt: dt)
            updateEnemies(dt: dt)
            if phase == .playing { checkShipCollisions() }
            checkCoreMissed()
        case .dying:
            updateProjectiles(dt: dt)
            updateEnemies(dt: dt)
            if phaseTime > 2.4 { afterDeath() }
        case .missionComplete:
            scrollX += scrollSpeed * dt
            ship.position.x += (scrollSpeed + 260 * min(1, phaseTime)) * dt
            ship.position.y += 60 * dt
            updateProjectiles(dt: dt)
            if phaseTime > 4.5 {
                loop += 1
                restart(atSector: 0)
            }
        case .gameOver:
            updateProjectiles(dt: dt)
        }
    }

    private func updateSector() {
        let s = course.sector(at: scrollX - viewHalfWidth * 0.2)
        if s.index != sectorIndex && s.index > sectorIndex {
            sectorIndex = s.index
            events.append(.sectorStarted(sectorIndex))
        }
    }

    private func updateShip(_ input: InputState, dt: Double) {
        let speedX = 235.0, speedY = 235.0
        var desired: Vec2
        if let t = input.target {
            let d = t - ship.position
            desired = Vec2(clamp(d.x * 5, -speedX, speedX), clamp(d.y * 5, -speedY, speedY))
        } else {
            desired = Vec2(clamp(input.move.x, -1, 1) * speedX, clamp(input.move.y, -1, 1) * speedY)
        }
        if fuel <= 0 {
            // Out of fuel: the engine dies and the ship sinks.
            desired = Vec2(-40, -150)
        }
        // Smooth response (slightly gentler vertically for fine cave alignment)
        let kx = min(1, dt * 10.0)
        let ky = min(1, dt * 8.5)
        let rel = Vec2(ship.velocity.x - scrollSpeed, ship.velocity.y)
        let newRel = Vec2(rel.x + (desired.x - rel.x) * kx, rel.y + (desired.y - rel.y) * ky)
        ship.velocity = Vec2(newRel.x + scrollSpeed, newRel.y)
        ship.position += ship.velocity * dt
        ship.pitch = clamp(newRel.y / speedY, -1, 1)

        // Keep the ship in its band of the screen
        let left = scrollX - viewHalfWidth + 40, right = scrollX + viewHalfWidth * 0.3
        if ship.position.x < left { ship.position.x = left; ship.velocity.x = max(ship.velocity.x, scrollSpeed) }
        if ship.position.x > right { ship.position.x = right; ship.velocity.x = min(ship.velocity.x, scrollSpeed) }
        if ship.position.y > 700 { ship.position.y = 700; ship.velocity.y = min(0, ship.velocity.y) }

        // Fuel
        fuel = max(0, fuel - 2.5 * (1 + 0.1 * Double(loop)) * dt)
        if fuel < 25 && !fuelWarned {
            fuelWarned = true
            events.append(.fuelLow)
        }
        if fuel >= 30 { fuelWarned = false }

        // Weapons
        ship.fireCooldown -= dt
        ship.bombCooldown -= dt
        if input.fire && ship.fireCooldown <= 0 && lasers.count < 4 {
            lasers.append(Laser(position: ship.nose, velocity: Vec2(scrollSpeed + 900, 0), life: 0.85))
            ship.fireCooldown = 0.13
            events.append(.laserFired(ship.nose))
        }
        if input.bomb && ship.bombCooldown <= 0 && bombs.count < 2 {
            let p = ship.position + Vec2(-2, -9)
            bombs.append(Bomb(position: p, velocity: Vec2(ship.velocity.x * 0.92, min(ship.velocity.y, 0) - 30)))
            ship.bombCooldown = 0.35
            events.append(.bombDropped(p))
        }
    }

    private func updateProjectiles(dt: Double) {
        // Lasers
        var i = 0
        while i < lasers.count {
            var l = lasers[i]
            l.position += l.velocity * dt
            l.life -= dt
            var remove = l.life <= 0 || l.position.x > scrollX + viewHalfWidth + 40
            if !remove && course.isSolid(l.position) {
                remove = true
                events.append(.laserHitGround(l.position, course.normal(l.position - Vec2(6, 0))))
            }
            if !remove { remove = laserHits(l.position) }
            if remove { lasers.remove(at: i) } else { lasers[i] = l; i += 1 }
        }
        // Bombs
        i = 0
        while i < bombs.count {
            var b = bombs[i]
            b.velocity.y -= 520 * dt
            b.velocity.x += (scrollSpeed * 0.6 - b.velocity.x) * min(1, dt * 0.8)
            b.position += b.velocity * dt
            var hit = course.isSolid(b.position) || b.position.y < -20
            if !hit {
                hit = rockets.contains { $0.alive && $0.center.distance(to: b.position) < 16 }
                    || depots.contains { $0.alive && $0.center.distance(to: b.position) < 20 }
                    || beacons.contains { $0.alive && $0.center.distance(to: b.position) < 20 }
                    || (core.map { $0.alive && $0.center.distance(to: b.position) < 44 } ?? false)
                    || drones.contains { $0.alive && $0.position.distance(to: b.position) < 16 }
            }
            if hit {
                explodeBomb(at: b.position)
                bombs.remove(at: i)
            } else {
                bombs[i] = b
                i += 1
            }
        }
    }

    private func laserHits(_ p: Vec2) -> Bool {
        for m in meteors where m.position.distance(to: p) < m.radius + 2 {
            events.append(.laserBlocked(p))
            return true
        }
        for j in rockets.indices where rockets[j].alive {
            let c = rockets[j].center
            if abs(p.x - c.x) < 9 && abs(p.y - c.y) < 20 {
                destroyRocket(j)
                return true
            }
        }
        for j in drones.indices where drones[j].alive && drones[j].position.distance(to: p) < 16 {
            drones[j].alive = false
            events.append(.droneDestroyed(drones[j].position))
            addScore(100, at: drones[j].position)
            return true
        }
        for j in depots.indices where depots[j].alive && abs(p.x - depots[j].center.x) < 24 && abs(p.y - depots[j].center.y) < 15 {
            destroyDepot(j)
            return true
        }
        for j in beacons.indices where beacons[j].alive && beacons[j].center.distance(to: p) < 18 {
            destroyBeacon(j)
            return true
        }
        if var c = core, c.alive, c.center.distance(to: p) < 42 {
            damageCore(&c, by: 1)
            core = c
            return true
        }
        return false
    }

    private func explodeBomb(at p: Vec2) {
        events.append(.bombExploded(p))
        let r = 34.0
        for j in rockets.indices where rockets[j].alive && rockets[j].center.distance(to: p) < r + 10 { destroyRocket(j) }
        for j in depots.indices where depots[j].alive && depots[j].center.distance(to: p) < r + 14 { destroyDepot(j) }
        for j in beacons.indices where beacons[j].alive && beacons[j].center.distance(to: p) < r + 12 { destroyBeacon(j) }
        for j in drones.indices where drones[j].alive && drones[j].position.distance(to: p) < r {
            drones[j].alive = false
            events.append(.droneDestroyed(drones[j].position))
            addScore(100, at: drones[j].position)
        }
        if var c = core, c.alive, c.center.distance(to: p) < r + 40 {
            damageCore(&c, by: 3)
            core = c
        }
    }

    private func destroyRocket(_ j: Int) {
        rockets[j].alive = false
        let airborne = rockets[j].state == .flying
        events.append(.destroyed(rockets[j].center, .rocket, airborne: airborne))
        addScore(airborne ? 80 : 50, at: rockets[j].center)
    }

    private func destroyDepot(_ j: Int) {
        depots[j].alive = false
        events.append(.destroyed(depots[j].center, .fuel, airborne: false))
        let gain = 18.0
        let before = fuel
        fuel = min(Game.maxFuel, fuel + gain)
        events.append(.fuelGained(Int(fuel - before)))
        addScore(150, at: depots[j].center)
    }

    private func destroyBeacon(_ j: Int) {
        beacons[j].alive = false
        events.append(.destroyed(beacons[j].center, .beacon, airborne: false))
        addScore(beacons[j].bonus, at: beacons[j].center)
    }

    private func damageCore(_ c: inout CommandCore, by n: Int) {
        c.health -= n
        c.hitFlash = 0.2
        if c.health <= 0 {
            c.alive = false
            events.append(.coreDestroyed(c.center))
            addScore(1000 + 500 * loop, at: c.center)
            missions += 1
            phase = .missionComplete
            phaseTime = 0
        } else {
            events.append(.coreHit(c.center, c.health))
        }
    }

    private func updateEnemies(dt: Double) {
        let ahead = scrollX + viewHalfWidth + 80
        let behind = scrollX - viewHalfWidth - 120

        // Rockets
        for j in rockets.indices where rockets[j].alive {
            var r = rockets[j]
            if r.position.x < behind { rockets[j].alive = r.state == .waiting ? r.alive : false; continue }
            switch r.state {
            case .waiting:
                if phase == .playing && r.willLaunch && r.base.x - ship.position.x < r.trigger && r.base.x < ahead {
                    r.state = .flying
                    events.append(.rocketLaunched(r.position))
                }
            case .flying:
                r.flightTime += dt
                r.velocity.y = min(360 + 40 * Double(loop), r.velocity.y + 470 * dt)
                r.position += r.velocity * dt
                if r.position.y > 820 || course.isSolid(r.center + Vec2(0, 18)) && r.flightTime > 0.3 {
                    if r.position.y <= 820 {
                        events.append(.destroyed(r.center, .rocket, airborne: true))
                    }
                    r.alive = false
                }
            }
            rockets[j] = r
        }

        // Drone waves in the drone field
        let kind = currentSector.kind
        spawnClock -= dt
        if phase == .playing && kind == .swarm && sectorProgress > 0.05 && sectorProgress < 0.92 && spawnClock <= 0 {
            spawnClock = max(1.1, 2.0 - 0.2 * Double(loop))
            let x = ahead
            let fy = course.floorAt(x)
            let baseY = rng.range(max(fy + 90, 260), 620)
            let count = 3 + Int(rng.next() % 3)
            let homing = rng.chance(0.3 + 0.1 * Double(loop))
            for k in 0..<count {
                drones.append(Drone(position: Vec2(x + Double(k) * 46, baseY), baseY: baseY, phase: Double(k) * 0.7,
                                    speed: rng.range(110, 160) + 20 * Double(loop), amplitude: rng.range(40, 90), homing: homing))
            }
        }
        // Meteors
        if phase == .playing && kind == .meteors && sectorProgress > 0.04 && sectorProgress < 0.95 && spawnClock <= 0 {
            spawnClock = max(0.28, 0.6 - 0.07 * Double(loop))
            let x = ahead + 40
            let fy = course.floorAt(x - 300)
            let y = rng.range(fy + 50, 700)
            let r = rng.range(11, 22)
            meteors.append(Meteor(position: Vec2(x, y), velocity: Vec2(-rng.range(260, 420), rng.range(-50, 20)), radius: r,
                                  spin: rng.range(-4, 4)))
        }

        for j in drones.indices where drones[j].alive {
            var d = drones[j]
            d.phase += dt * 2.4
            d.position.x -= d.speed * dt
            var y = d.baseY + sin(d.phase) * d.amplitude
            if d.homing && ship.alive {
                d.baseY += clamp(ship.position.y - d.baseY, -70 * dt, 70 * dt)
                y = d.baseY + sin(d.phase) * d.amplitude * 0.5
            }
            let fy = course.floorAt(d.position.x)
            d.position.y = max(y, fy + 24)
            if d.position.x < behind { d.alive = false }
            drones[j] = d
        }
        drones.removeAll { !$0.alive }

        for j in meteors.indices {
            meteors[j].position += meteors[j].velocity * dt
            meteors[j].angle += meteors[j].spin * dt
        }
        meteors.removeAll { m in
            if m.position.x < behind { return true }
            if course.isSolid(m.position - Vec2(0, m.radius * 0.6)) {
                events.append(.bombExploded(m.position))
                return true
            }
            return false
        }

        if var c = core { c.hitFlash = max(0, c.hitFlash - dt); core = c }
    }

    private func checkShipCollisions() {
        guard ship.alive else { return }
        for p in ship.hullPoints where course.isSolid(p) { killShip(); return }
        let p = ship.position
        for r in rockets where r.alive {
            let c = r.center
            if abs(p.x - c.x) < 20 && abs(p.y - c.y) < 24 { killShip(); return }
        }
        for d in drones where d.alive && d.position.distance(to: p) < 24 { killShip(); return }
        for m in meteors where m.position.distance(to: p) < m.radius + 11 { killShip(); return }
        for d in depots where d.alive && abs(p.x - d.center.x) < 34 && abs(p.y - d.center.y) < 20 { killShip(); return }
        for b in beacons where b.alive && b.center.distance(to: p) < 28 { killShip(); return }
        if let c = core, c.alive, c.center.distance(to: p) < 56 { killShip(); return }
    }

    private func checkCoreMissed() {
        guard phase == .playing, let c = core, c.alive else { return }
        if scrollX - viewHalfWidth > c.base.x + 120 {
            events.append(.targetMissed)
            restart(atSector: SectorKind.fortress.rawValue)
        }
    }

    private func killShip() {
        guard ship.alive else { return }
        ship.alive = false
        events.append(.shipDestroyed(ship.position))
        phase = .dying
        phaseTime = 0
    }

    private func afterDeath() {
        if lives <= 0 {
            phase = .gameOver
            phaseTime = 0
            events.append(.gameOver)
            return
        }
        lives -= 1
        restart(atSector: sectorIndex)
        events.append(.respawned)
    }

    private func addScore(_ points: Int, at p: Vec2) {
        score += points
        events.append(.scored(p, points))
        while score >= nextExtraLife {
            nextExtraLife += Game.extraLifeEvery
            lives += 1
            events.append(.extraLife)
        }
    }

    // MARK: Test and screenshot hooks

    public func debugJump(toSector index: Int, progress: Double = 0) {
        restart(atSector: index)
        let s = course.sectors[index]
        scrollX = s.startX + viewHalfWidth * 0.55 + (s.endX - s.startX) * progress
        rebuildObjects(from: scrollX - viewHalfWidth)
        let x = scrollX - viewHalfWidth * 0.5
        let floorY = course.floorAt(x), ceil = course.ceilingAt(x)
        ship.position = Vec2(x, min(max(floorY + 150, (floorY + min(ceil, 690)) / 2), 600))
    }

    public func debugPlaceShip(_ p: Vec2) { ship.position = p; ship.velocity = Vec2(scrollSpeed, 0) }
    public func debugSetFuel(_ f: Double) { fuel = f }
}
