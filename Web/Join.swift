import AppleShims
import RocketRaidCore

/// What the page and the tests ask of this game (see BBCGameKit/Web/Sources/Game/WebMain.swift).
extension WebGame {
    /// True while initials are being typed, when the number keys are letters of a name and not function keys.
    var isTyping: Bool { scene.screen == .initials }

    func testState(_ which: Int32) -> Double {
        let g = scene.currentGame
        switch which {
        case 0: return Double(g?.score ?? 0)
        case 1: return Double(g?.lives ?? 0)
        case 2: return Double((g?.sectorIndex ?? 0) + 1)
        case 3: return Double(g.map { $0.rockets.filter(\.alive).count + $0.drones.filter(\.alive).count } ?? 0)
        case 4:
            switch scene.screen {
            case .title: return 0
            case .initials: return 2
            case .playing, .paused: return g?.phase == .gameOver ? 3 : 1
            }
        case 6: return scene.screen == .paused ? 1 : 0
        case 8: return Double(g?.missions ?? 0)
        default: return g.map { $0.ship.position.x - $0.scrollX } ?? 0      // across the picture, as the course scrolls by itself
        }
    }

    /// 0 goes to that sector, 1 puts the ship in front of the command core, 2 flies it into the ground.
    func testSet(_ which: Int32, _ value: Int) {
        guard let g = scene.currentGame else { return }
        switch which {
        case 0: g.debugJump(toSector: value % g.course.sectors.count, progress: 0.3)
        case 1:
            guard let core = g.course.spawns.first(where: { $0.kind == .core }), let last = g.course.sectors.last else { return }
            let start = last.startX + g.viewHalfWidth * 0.55
            g.debugJump(toSector: last.index, progress: (core.position.x - 100 - start) / (last.endX - last.startX))
            g.debugPlaceShip(core.position + Vec2(-260, 38))
        default: g.debugPlaceShip(Vec2(g.scrollX, g.course.floorAt(g.scrollX) - 30))
        }
    }
}

extension Renderer {
    /// The shape and material of the ground, which the backdrop is drawn from.
    func setCourse(_ course: Course) { setField(course.sdf, width: course.sdfWidth, height: course.sdfHeight) }
}
