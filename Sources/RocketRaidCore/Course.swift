import Foundation

public enum Material: Int, Sendable {
    case rock = 0, city = 1, fortress = 2, crater = 3
}

public enum SectorKind: Int, Sendable, CaseIterable {
    case highlands, swarm, meteors, caverns, metropolis, fortress

    public var name: String {
        switch self {
        case .highlands: return "HIGHLANDS"
        case .swarm: return "DRONE FIELD"
        case .meteors: return "METEOR BELT"
        case .caverns: return "CAVERNS"
        case .metropolis: return "METROPOLIS"
        case .fortress: return "FORTRESS"
        }
    }

    public var briefing: String {
        switch self {
        case .highlands: return "Bomb the fuel depots. Watch for launching rockets."
        case .swarm: return "Interceptor drones inbound."
        case .meteors: return "Meteors cannot be destroyed. Dodge them."
        case .caverns: return "Low ceiling ahead. Keep it steady."
        case .metropolis: return "Thread the towers."
        case .fortress: return "Destroy the command core."
        }
    }
}

public struct Sector: Sendable {
    public var kind: SectorKind
    public var startX: Double
    public var endX: Double
    public var index: Int { kind.rawValue }
}

public enum SpawnKind: Sendable, Equatable {
    case rocket, fuel, beacon, core
}

public struct GroundSpawn: Sendable {
    public var kind: SpawnKind
    public var position: Vec2
    public var sector: Int
}

/// The whole strike course: six sectors of terrain built from seeded noise, plus a distance field.
public final class Course {
    public static let height: Double = 720
    public static let sectorLength: Double = 4200
    public static let openCeiling: Double = 900
    public static let sdfY0: Double = -40
    public static let sdfY1: Double = 760
    public static let sdfResolution: Double = 4
    public static let sdfRange: Double = 64
    public static let materialStep: Double = 32

    public let sectors: [Sector]
    public let floor: [Vec2]
    public let ceiling: [Vec2]
    public let spawns: [GroundSpawn]
    public let length: Double
    /// One material per 32-unit column.
    public let materials: [UInt8]

    public let sdfWidth: Int
    public let sdfHeight: Int
    /// RGBA per texel: signed distance, depth below floor, material, enclosure (ceiling present 0...1).
    public let sdf: [Float]

    public init(seed: UInt64 = 1982) {
        var rng = GameRNG(seed: seed)
        let L = Course.sectorLength
        var sectors: [Sector] = []
        var floorPts: [Vec2] = []
        var ceilPts: [Vec2] = []
        var spawns: [GroundSpawn] = []
        var mats: [UInt8] = []

        for kind in SectorKind.allCases {
            let x0 = Double(kind.rawValue) * L
            sectors.append(Sector(kind: kind, startX: x0, endX: x0 + L))
            var g = SectorBuilder(kind: kind, x0: x0, length: L, rng: GameRNG(seed: rng.next()))
            g.build()
            floorPts.append(contentsOf: g.floor)
            ceilPts.append(contentsOf: g.ceiling)
            spawns.append(contentsOf: g.spawns)
            mats.append(contentsOf: g.materials)
        }
        // Run-out after the fortress so the scroll never sees an edge.
        let end = Double(SectorKind.allCases.count) * L
        floorPts.append(Vec2(end + 2000, 110))
        ceilPts.append(Vec2(end + 2000, Course.openCeiling))

        self.sectors = sectors
        self.floor = floorPts
        self.ceiling = ceilPts
        self.spawns = spawns
        self.length = end
        self.materials = mats

        // Distance field over the whole course.
        let res = Course.sdfResolution
        let sw = Int((end + 1000) / res)
        let sh = Int((Course.sdfY1 - Course.sdfY0) / res)
        sdfWidth = sw
        sdfHeight = sh
        var field = [Float](repeating: 0, count: sw * sh * 4)
        let range = Course.sdfRange
        let fl = floorPts, cl = ceilPts
        // Segment start indices per texel column window, found by a moving pointer.
        var fi = 0, ci = 0
        for tx in 0..<sw {
            let x = (Double(tx) + 0.5) * res
            while fi + 1 < fl.count && fl[fi + 1].x < x - range { fi += 1 }
            while ci + 1 < cl.count && cl[ci + 1].x < x - range { ci += 1 }
            var fEnd = fi
            while fEnd + 1 < fl.count && fl[fEnd].x <= x + range { fEnd += 1 }
            var cEnd = ci
            while cEnd + 1 < cl.count && cl[cEnd].x <= x + range { cEnd += 1 }
            let fy = Course.evaluate(fl, x, hint: fi)
            let cy = Course.evaluate(cl, x, hint: ci)
            let mi = min(mats.count - 1, Int(x / Course.materialStep))
            let mat = Float(mi >= 0 ? mats[mi] : 0)
            // Enclosure: how low the ceiling hangs (1 when inside caverns).
            let enclosed = Float(clamp((Course.openCeiling - cy) / 200, 0, 1))
            for ty in 0..<sh {
                let y = Course.sdfY0 + (Double(ty) + 0.5) * res
                let p = Vec2(x, y)
                var best = range
                if fEnd > fi {
                    for i in fi..<fEnd {
                        let d = distanceToSegment(p, fl[i], fl[i + 1])
                        if d < best { best = d }
                    }
                }
                if cEnd > ci && cy < Course.openCeiling - 1 {
                    for i in ci..<cEnd {
                        let d = distanceToSegment(p, cl[i], cl[i + 1])
                        if d < best { best = d }
                    }
                }
                let inside = y < fy || y > cy
                let idx = (ty * sw + tx) * 4
                field[idx] = Float(inside ? -best : best)
                field[idx + 1] = Float(fy - y)
                field[idx + 2] = mat
                field[idx + 3] = enclosed
            }
        }
        sdf = field
    }

    /// Height of a polyline at x (points sorted by x; equal x values make vertical steps).
    static func evaluate(_ pts: [Vec2], _ x: Double, hint: Int = 0) -> Double {
        guard let first = pts.first, let last = pts.last else { return 0 }
        if x <= first.x { return first.y }
        if x >= last.x { return last.y }
        var lo = 0, hi = pts.count - 1
        if hint > 0 && hint < pts.count && pts[hint].x <= x { lo = hint }
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if pts[mid].x <= x { lo = mid } else { hi = mid }
        }
        let a = pts[lo], b = pts[hi]
        let w = b.x - a.x
        if w < 1e-6 { return b.y }
        return a.y + (b.y - a.y) * (x - a.x) / w
    }

    public func floorAt(_ x: Double) -> Double { Course.evaluate(floor, x) }
    public func ceilingAt(_ x: Double) -> Double { Course.evaluate(ceiling, x) }

    public func isSolid(_ p: Vec2) -> Bool {
        p.y < floorAt(p.x) || p.y > ceilingAt(p.x)
    }

    public func sector(at x: Double) -> Sector {
        let i = clamp(Int(x / Course.sectorLength), 0, sectors.count - 1)
        return sectors[i]
    }

    public func material(at x: Double) -> Material {
        let i = clamp(Int(x / Course.materialStep), 0, materials.count - 1)
        return Material(rawValue: Int(materials[i])) ?? .rock
    }

    public func distance(_ p: Vec2) -> Double {
        let res = Course.sdfResolution
        let u = p.x / res - 0.5, v = (p.y - Course.sdfY0) / res - 0.5
        let x0 = Int(u.rounded(.down)), y0 = Int(v.rounded(.down))
        let fx = u - Double(x0), fy = v - Double(y0)
        func at(_ x: Int, _ y: Int) -> Double {
            let xx = clamp(x, 0, sdfWidth - 1), yy = clamp(y, 0, sdfHeight - 1)
            return Double(sdf[(yy * sdfWidth + xx) * 4])
        }
        let a = at(x0, y0), b = at(x0 + 1, y0), c = at(x0, y0 + 1), d = at(x0 + 1, y0 + 1)
        return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy
    }

    public func normal(_ p: Vec2) -> Vec2 {
        let e = 3.0
        let g = Vec2(distance(p + Vec2(e, 0)) - distance(p - Vec2(e, 0)),
                     distance(p + Vec2(0, e)) - distance(p - Vec2(0, e)))
        let n = g.normalized
        return n == .zero ? Vec2(0, 1) : n
    }
}

// MARK: - Sector generation

/// Smooth 1D value noise with cosine interpolation.
struct Noise1D {
    var knots: [Double]
    var spacing: Double

    init(rng: inout GameRNG, length: Double, spacing: Double) {
        self.spacing = spacing
        knots = (0...(Int(length / spacing) + 3)).map { _ in rng.unit() }
    }

    func at(_ x: Double) -> Double {
        let u = max(0, x) / spacing
        let i = min(Int(u), knots.count - 2)
        let f = u - Double(i)
        let t = (1 - cos(min(1, f) * .pi)) / 2
        return knots[i] * (1 - t) + knots[i + 1] * t
    }
}

struct SectorBuilder {
    let kind: SectorKind
    let x0: Double
    let length: Double
    var rng: GameRNG
    var floor: [Vec2] = []
    var ceiling: [Vec2] = []
    var spawns: [GroundSpawn] = []
    var materials: [UInt8] = []

    static let joinHeight: Double = 110
    static let step: Double = 24

    init(kind: SectorKind, x0: Double, length: Double, rng: GameRNG) {
        self.kind = kind
        self.x0 = x0
        self.length = length
        self.rng = rng
    }

    /// Blend weight: 0 at the sector edges, 1 in the middle (keeps sectors joined smoothly).
    func edge(_ x: Double, _ ramp: Double = 260) -> Double {
        let a = clamp(x / ramp, 0, 1), b = clamp((length - x) / ramp, 0, 1)
        let s = min(a, b)
        return s * s * (3 - 2 * s)
    }

    mutating func build() {
        let mat: Material
        switch kind {
        case .highlands, .swarm, .caverns: mat = .rock
        case .meteors: mat = .crater
        case .metropolis: mat = .city
        case .fortress: mat = .fortress
        }
        let cols = Int(length / Course.materialStep)
        materials = [UInt8](repeating: UInt8(mat.rawValue), count: cols)

        switch kind {
        case .metropolis: buildCity()
        case .fortress: buildFortress()
        default: buildNatural()
        }
    }

    /// Floor by sampling a height function, with flat pads for ground objects.
    mutating func buildNatural() {
        let n1 = Noise1D(rng: &rng, length: length, spacing: 420)
        let n2 = Noise1D(rng: &rng, length: length, spacing: 130)
        let n3 = Noise1D(rng: &rng, length: length, spacing: 300)
        let n4 = Noise1D(rng: &rng, length: length, spacing: 170)
        var mesas: [(Double, Double, Double)] = []
        var craters: [(Double, Double, Double)] = []
        if kind == .swarm {
            var x = 500.0
            while x < length - 600 {
                let w = rng.range(160, 380)
                mesas.append((x, w, rng.range(90, 190)))
                x += w + rng.range(300, 700)
            }
        }
        if kind == .meteors {
            var x = 400.0
            while x < length - 400 {
                let r = rng.range(70, 150)
                craters.append((x, r, rng.range(45, 85)))
                x += r * 2 + rng.range(120, 420)
            }
        }

        func height(_ x: Double) -> Double {
            var y: Double
            switch kind {
            case .highlands:
                let ridge = pow(n1.at(x), 1.4)
                y = 80 + 290 * ridge + 70 * (n2.at(x) - 0.5)
            case .swarm:
                y = 85 + 55 * n1.at(x) + 20 * (n2.at(x) - 0.5)
                for (mx, w, h) in mesas {
                    let slope = 70.0
                    let d = x - mx
                    var k = 0.0
                    if d > -slope && d < 0 { k = (d + slope) / slope }
                    if d >= 0 && d <= w { k = 1 }
                    if d > w && d < w + slope { k = 1 - (d - w) / slope }
                    y += h * k
                }
            case .meteors:
                y = 140 + 50 * n1.at(x) + 16 * (n2.at(x) - 0.5)
                for (cx, r, depth) in craters {
                    let d = abs(x - cx) / r
                    if d < 1.25 {
                        let bowl = d < 1 ? -depth * (1 - d * d) : 0
                        let rim = 26 * exp(-pow((d - 1) * 4, 2))
                        y += bowl + rim
                    }
                }
            case .caverns:
                y = 70 + 150 * n1.at(x) + 40 * (n2.at(x) - 0.5)
            default:
                y = 110
            }
            return clamp(y, 40, 470)
        }

        // Sample the floor
        var xs: [Double] = []
        var ys: [Double] = []
        var x = 0.0
        while x <= length + 0.1 {
            xs.append(x)
            let e = edge(x)
            ys.append(SectorBuilder.joinHeight * (1 - e) + height(x) * e)
            x += SectorBuilder.step
        }

        // Ground objects on flattened pads
        placeGroundObjects(xs: xs, ys: &ys)
        floor = zip(xs, ys).map { Vec2(x0 + $0, $1) }

        // Ceiling
        if kind == .caverns {
            var cx = 0.0
            while cx <= length + 0.1 {
                let fy = SectorBuilder.joinHeight * (1 - edge(cx)) + height(cx) * edge(cx)
                let progress = cx / length
                var gap = 330 - 110 * progress + 70 * (n3.at(cx) - 0.5)
                // Stalactites
                gap -= 70 * pow(max(0, n4.at(cx) - 0.55) / 0.45, 2)
                gap = max(gap, 200)
                let target = min(fy + gap, 690)
                let e = edge(cx, 420)
                ceiling.append(Vec2(x0 + cx, Course.openCeiling * (1 - e) + max(target, fy + 190) * e))
                cx += SectorBuilder.step
            }
        } else {
            ceiling = [Vec2(x0, Course.openCeiling), Vec2(x0 + length, Course.openCeiling)]
        }
    }

    mutating func placeGroundObjects(xs: [Double], ys: inout [Double]) {
        let (rockets, fuel, beacons): (Int, Int, Int)
        switch kind {
        case .highlands: (rockets, fuel, beacons) = (16, 7, 2)
        case .swarm: (rockets, fuel, beacons) = (7, 6, 2)
        case .meteors: (rockets, fuel, beacons) = (6, 7, 2)
        case .caverns: (rockets, fuel, beacons) = (14, 6, 2)
        default: (rockets, fuel, beacons) = (0, 0, 0)
        }
        var kinds: [SpawnKind] = Array(repeating: .rocket, count: rockets) + Array(repeating: .fuel, count: fuel)
            + Array(repeating: .beacon, count: beacons)
        // Shuffle deterministically
        for i in stride(from: kinds.count - 1, to: 0, by: -1) {
            let j = Int(rng.next() % UInt64(i + 1))
            kinds.swapAt(i, j)
        }
        let first = 420.0, last = length - 300
        let spacing = (last - first) / Double(max(1, kinds.count))
        for (k, kind) in kinds.enumerated() {
            let x = first + spacing * (Double(k) + rng.range(0.15, 0.85))
            let i = clamp(Int(x / SectorBuilder.step), 2, xs.count - 3)
            // Avoid crater bowls: use the higher of the local samples as the pad height.
            let h = ys[(i - 1)...(i + 1)].max() ?? ys[i]
            for j in (i - 1)...(i + 1) { ys[j] = h }
            spawns.append(GroundSpawn(kind: kind, position: Vec2(x0 + xs[i], h), sector: self.kind.rawValue))
        }
    }

    /// City: tower blocks with vertical walls and objects on the rooftops.
    mutating func buildCity() {
        var pts: [Vec2] = [Vec2(x0, SectorBuilder.joinHeight)]
        var x = 300.0
        pts.append(Vec2(x0 + x, SectorBuilder.joinHeight))
        var street = 70.0
        var placed = 0
        while x < length - 380 {
            let w = rng.range(70, 160)
            let isStreet = rng.chance(0.22)
            let progress = x / length
            let h = isStreet ? street : rng.range(130, 300 + 160 * progress)
            pts.append(Vec2(x0 + x, h))
            pts.append(Vec2(x0 + x + w, h))
            if !isStreet && w >= 80 {
                let roll = rng.unit()
                let kind: SpawnKind = roll < 0.55 ? .rocket : (roll < 0.85 ? .fuel : .beacon)
                spawns.append(GroundSpawn(kind: kind, position: Vec2(x0 + x + w / 2, h), sector: self.kind.rawValue))
                placed += 1
            }
            x += w
            // Step down/up next to the previous block: insert a tiny horizontal offset for a vertical wall.
            x += 0.5
            street = rng.range(55, 80)
        }
        pts.append(Vec2(x0 + x, SectorBuilder.joinHeight))
        pts.append(Vec2(x0 + length, SectorBuilder.joinHeight))
        floor = pts
        ceiling = [Vec2(x0, Course.openCeiling), Vec2(x0 + length, Course.openCeiling)]
    }

    /// Fortress: bastions, a low armoured ceiling and the command core on a final platform.
    mutating func buildFortress() {
        var fpts: [Vec2] = [Vec2(x0, SectorBuilder.joinHeight), Vec2(x0 + 260, SectorBuilder.joinHeight)]
        var cpts: [Vec2] = [Vec2(x0, Course.openCeiling), Vec2(x0 + 200, Course.openCeiling)]
        var x = 260.0
        let coreX = length - 700
        while x < coreX - 400 {
            let w = rng.range(120, 260)
            let h = rng.range(90, 250)
            let slope = 40.0
            fpts.append(Vec2(x0 + x + slope, h))
            fpts.append(Vec2(x0 + x + w - slope, h))
            if w > 150 && rng.chance(0.7) {
                spawns.append(GroundSpawn(kind: rng.chance(0.6) ? .rocket : .fuel, position: Vec2(x0 + x + w / 2, h),
                                          sector: kind.rawValue))
            }
            fpts.append(Vec2(x0 + x + w, rng.range(80, 110)))
            x += w + rng.range(40, 120)
            fpts.append(Vec2(x0 + x, fpts.last!.y))
        }
        // Approach to the core
        fpts.append(Vec2(x0 + coreX - 260, 100))
        fpts.append(Vec2(x0 + coreX - 180, 150))
        fpts.append(Vec2(x0 + coreX + 180, 150))
        fpts.append(Vec2(x0 + coreX + 260, 100))
        spawns.append(GroundSpawn(kind: .core, position: Vec2(x0 + coreX, 150), sector: kind.rawValue))
        fpts.append(Vec2(x0 + length - 200, SectorBuilder.joinHeight))
        fpts.append(Vec2(x0 + length, SectorBuilder.joinHeight))
        floor = fpts

        // Armoured ceiling with hanging pylons, opening up above the core.
        var cx = 200.0
        while cx < coreX - 420 {
            let fy = Course.evaluate(fpts.map { Vec2($0.x - x0, $0.y) }, cx)
            let base = max(fy + 260, 560 - 50 * rng.unit())
            cpts.append(Vec2(x0 + cx + 60, min(690, base)))
            if rng.chance(0.35) {
                cpts.append(Vec2(x0 + cx + 90, min(690, base) - rng.range(50, 90)))
                cpts.append(Vec2(x0 + cx + 130, min(690, base) - rng.range(50, 90)))
            }
            cx += rng.range(160, 260)
            cpts.append(Vec2(x0 + cx, min(690, base)))
        }
        cpts.append(Vec2(x0 + coreX - 300, Course.openCeiling))
        cpts.append(Vec2(x0 + length, Course.openCeiling))
        ceiling = cpts
    }
}
