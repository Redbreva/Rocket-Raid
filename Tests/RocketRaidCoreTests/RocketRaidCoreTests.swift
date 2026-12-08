import XCTest
@testable import RocketRaidCore

final class CourseTests: XCTestCase {
    static let course = Course()

    func testSixSectorsInOrder() {
        let c = Self.course
        XCTAssertEqual(c.sectors.map(\.kind), SectorKind.allCases)
        XCTAssertEqual(c.length, Course.sectorLength * 6)
    }

    func testPolylinesSortedByX() {
        for pts in [Self.course.floor, Self.course.ceiling] {
            for i in 1..<pts.count {
                XCTAssertLessThanOrEqual(pts[i - 1].x, pts[i].x + 1e-9, "point \(i)")
            }
        }
    }

    /// The ship (about 40 x 16) must always have room: the gap between floor and ceiling never closes.
    func testCorridorAlwaysPassable() {
        let c = Self.course
        var x = 0.0
        while x < c.length {
            let gap = min(c.ceilingAt(x), 700) - c.floorAt(x)
            XCTAssertGreaterThan(gap, 150, "corridor too narrow at x=\(x)")
            x += 8
        }
    }

    func testGroundObjectsSitOnTheFloor() {
        let c = Self.course
        for s in c.spawns {
            XCTAssertEqual(c.floorAt(s.position.x), s.position.y, accuracy: 1.0, "\(s.kind) at \(s.position.x)")
            XCTAssertFalse(c.isSolid(s.position + Vec2(0, 4)))
        }
    }

    func testEverySectorHasTargetsAndOneCore() {
        let c = Self.course
        for s in c.sectors {
            XCTAssertGreaterThan(c.spawns.filter { $0.sector == s.index }.count, 3, s.kind.name)
        }
        XCTAssertEqual(c.spawns.filter { $0.kind == .core }.count, 1)
    }

    func testDistanceFieldSigns() {
        let c = Self.course
        XCTAssertLessThan(c.distance(Vec2(500, 5)), 0)
        XCTAssertGreaterThan(c.distance(Vec2(500, 650)), 0)
    }
}

final class GameTests: XCTestCase {
    func newGame() -> Game { Game(seed: 7, course: CourseTests.course) }

    func testScrollAdvances() {
        let g = newGame()
        let x0 = g.scrollX
        for _ in 0..<120 { g.step(InputState(), dt: 1.0 / 120) }
        XCTAssertEqual(g.scrollX - x0, Game.baseScroll, accuracy: 1)
    }

    func testFuelDrains() {
        let g = newGame()
        for _ in 0..<240 { g.step(InputState(move: Vec2(0, 0.3)), dt: 1.0 / 120) }
        XCTAssertLessThan(g.fuel, Game.maxFuel)
    }

    func testDivingIntoGroundKills() {
        let g = newGame()
        for _ in 0..<600 where g.phase == .playing { g.step(InputState(move: Vec2(0, -1)), dt: 1.0 / 120) }
        XCTAssertEqual(g.phase, .dying)
    }

    func testLaserAndBombFire() {
        let g = newGame()
        g.step(InputState(fire: true, bomb: true), dt: 1.0 / 120)
        XCTAssertEqual(g.lasers.count, 1)
        XCTAssertEqual(g.bombs.count, 1)
    }

    func testBombingDepotRefuels() {
        let g = newGame()
        g.debugSetFuel(40)
        guard let depot = g.depots.first else { return XCTFail("no depot") }
        g.debugJump(toSector: 0, progress: max(0, (depot.base.x - 900) / Course.sectorLength))
        g.debugSetFuel(40)
        // Drop from directly above the nearest depot
        guard let target = g.depots.first(where: { $0.base.x > g.scrollX - 300 }) else { return XCTFail("no depot ahead") }
        g.debugPlaceShip(Vec2(target.base.x - 10, target.base.y + 60))
        var refuelled = false
        for _ in 0..<120 {
            g.step(InputState(bomb: true), dt: 1.0 / 120)
            if g.drainEvents().contains(where: { if case .fuelGained = $0 { return true }; return false }) { refuelled = true }
        }
        XCTAssertTrue(refuelled)
    }

    func testCoreDestructionCompletesMission() {
        let g = newGame()
        g.debugJump(toSector: SectorKind.fortress.rawValue, progress: 0.8)
        guard let core = g.core else { return XCTFail("no core") }
        var done = false
        for _ in 0..<(120 * 4) where !done {
            g.debugPlaceShip(core.base + Vec2(-120, 60))
            g.step(InputState(fire: true), dt: 1.0 / 120)
            if g.phase == .missionComplete { done = true }
        }
        XCTAssertTrue(done)
        XCTAssertEqual(g.missions, 1)
    }

    func testHighScoreTable() {
        let store = HighScoreStore(url: nil)
        XCTAssertEqual(store.insert(HighScoreEntry(initials: "abc", score: 999_999, planet: 2)), 0)
        XCTAssertEqual(store.entries.first?.initials, "ABC")
    }

    func testStickCurveIsGentleNearCentreAndFullAtEdge() {
        XCTAssertEqual(InputState.shapeStick(Vec2(0, 0.05)).length, 0, accuracy: 1e-9)

        let smallY = InputState.shapeStick(Vec2(0, 0.25))
        XCTAssertGreaterThan(smallY.y, 0)
        XCTAssertLessThan(smallY.y, 0.08)

        let halfX = InputState.shapeStick(Vec2(0.5, 0)).x
        let halfY = InputState.shapeStick(Vec2(0, 0.5)).y
        XCTAssertLessThan(halfY, halfX)
        XCTAssertLessThan(halfX, 0.5)

        XCTAssertEqual(InputState.shapeStick(Vec2(1, 0)).x, 1.0, accuracy: 1e-6)
        XCTAssertEqual(InputState.shapeStick(Vec2(0, -1)).y, -1.0, accuracy: 1e-6)

        let samples = [0.15, 0.35, 0.65, 0.90, 1.0].map { InputState.shapeStick(Vec2(0, $0)).y }
        for i in 1..<samples.count {
            XCTAssertGreaterThan(samples[i], samples[i - 1])
        }
    }
}
