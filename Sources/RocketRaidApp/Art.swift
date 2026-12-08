import AppKit
import CoreGraphics
import CoreText

/// Original sprite art for ROCKET RAID, drawn procedurally so it stays crisp at any resolution.
/// Every design is drawn in its own design space (y up) and scaled into the atlas cell.
enum Art {
    typealias Add = (_ name: String, _ w: Int, _ h: Int, _ design: CGSize?, _ draw: @escaping (CGContext) -> Void) -> Void

    // MARK: helpers

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    static func path(_ pts: [(CGFloat, CGFloat)], close: Bool = true) -> CGPath {
        let p = CGMutablePath()
        guard let f = pts.first else { return p }
        p.move(to: CGPoint(x: f.0, y: f.1))
        for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.0, y: q.1)) }
        if close { p.closeSubpath() }
        return p
    }

    static func mirrored(_ pts: [(CGFloat, CGFloat)], about cx: CGFloat) -> [(CGFloat, CGFloat)] {
        pts.map { (2 * cx - $0.0, $0.1) }
    }

    static func linear(_ ctx: CGContext, _ p: CGPath, _ colors: [CGColor], _ a: CGPoint, _ b: CGPoint, locations: [CGFloat]? = nil) {
        ctx.saveGState()
        ctx.addPath(p)
        ctx.clip()
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: locations)!
        ctx.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    static func radial(_ ctx: CGContext, _ colors: [CGColor], center: CGPoint, radius: CGFloat, locations: [CGFloat]? = nil,
                       clip: CGPath? = nil) {
        ctx.saveGState()
        if let clip { ctx.addPath(clip); ctx.clip() }
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: locations)!
        ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
        ctx.restoreGState()
    }

    static func stroke(_ ctx: CGContext, _ p: CGPath, _ c: CGColor, _ w: CGFloat, cap: CGLineCap = .round) {
        ctx.saveGState()
        ctx.addPath(p)
        ctx.setStrokeColor(c)
        ctx.setLineWidth(w)
        ctx.setLineCap(cap)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }

    static func fill(_ ctx: CGContext, _ p: CGPath, _ c: CGColor) {
        ctx.saveGState()
        ctx.addPath(p)
        ctx.setFillColor(c)
        ctx.fillPath()
        ctx.restoreGState()
    }

    static func line(_ ctx: CGContext, _ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ c: CGColor, _ w: CGFloat) {
        stroke(ctx, path([a, b], close: false), c, w)
    }

    static func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2), transform: nil)
    }

    static func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, r: CGFloat = 0) -> CGPath {
        r > 0 ? CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
              : CGPath(rect: CGRect(x: x, y: y, width: w, height: h), transform: nil)
    }

    /// Diagonal hazard stripes clipped to a path.
    static func hazard(_ ctx: CGContext, _ clip: CGPath, from x0: CGFloat, to x1: CGFloat, y0: CGFloat, y1: CGFloat,
                       width: CGFloat, a: CGColor, b: CGColor) {
        ctx.saveGState()
        ctx.addPath(clip)
        ctx.clip()
        ctx.setFillColor(a)
        ctx.fill(CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
        ctx.setFillColor(b)
        var x = x0 - (y1 - y0)
        while x < x1 {
            ctx.addPath(path([(x, y0), (x + width, y0), (x + width + (y1 - y0), y1), (x + (y1 - y0), y1)]))
            ctx.fillPath()
            x += width * 2
        }
        ctx.restoreGState()
    }

    static func rivets(_ ctx: CGContext, _ pts: [(CGFloat, CGFloat)], r: CGFloat) {
        for p in pts {
            radial(ctx, [rgb(0.85, 0.87, 0.9), rgb(0.3, 0.32, 0.36)], center: CGPoint(x: p.0 - r * 0.3, y: p.1 + r * 0.3), radius: r * 1.2,
                   clip: circle(p.0, p.1, r))
        }
    }

    static func text(_ ctx: CGContext, _ s: String, at p: CGPoint, size: CGFloat, color: CGColor, font: String = "AvenirNextCondensed-Heavy",
                     kern: CGFloat = 0) {
        let f = CTFontCreateWithName(font as CFString, size, nil)
        let attr = NSAttributedString(string: s, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): f,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
            NSAttributedString.Key(kCTKernAttributeName as String): kern
        ])
        let line = CTLineCreateWithAttributedString(attr)
        let w = CTLineGetTypographicBounds(line, nil, nil, nil)
        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: p.x - CGFloat(w) / 2, y: p.y)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    // Palette
    static let steelLight = rgb(0.80, 0.83, 0.88)
    static let steelMid = rgb(0.46, 0.49, 0.56)
    static let steelDark = rgb(0.17, 0.18, 0.22)
    static let ink = rgb(0.05, 0.05, 0.07)
    static let amber = rgb(1.0, 0.68, 0.12)
    static let hazardDark = rgb(0.1, 0.1, 0.1)

    // MARK: registry

    static func register(_ add: Add) {
        add("white", 8, 8, nil) { ctx in
            ctx.setFillColor(rgb(1, 1, 1)); ctx.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        add("ship", 360, 180, CGSize(width: 120, height: 60), drawShip)
        add("shipLights", 360, 180, CGSize(width: 120, height: 60), drawShipLights)
        add("rocket", 120, 300, CGSize(width: 40, height: 100), drawRocket)
        add("pad", 180, 60, CGSize(width: 60, height: 20), drawPad)
        add("depot", 360, 180, CGSize(width: 120, height: 60), drawDepot)
        add("beacon", 180, 240, CGSize(width: 60, height: 80), drawBeaconMast)
        add("dish", 160, 160, CGSize(width: 50, height: 50), drawDish)
        add("drone", 240, 180, CGSize(width: 80, height: 60), drawDrone)
        add("droneEye", 240, 180, CGSize(width: 80, height: 60), drawDroneEye)
        add("meteor", 200, 200, CGSize(width: 100, height: 100), drawMeteor)
        add("core", 600, 480, CGSize(width: 200, height: 160), drawCore)
        add("coreGlow", 600, 480, CGSize(width: 200, height: 160), drawCoreGlow)
        add("coreRuin", 600, 480, CGSize(width: 200, height: 160), drawCoreRuin)
        add("bomb", 120, 60, CGSize(width: 40, height: 20), drawBomb)
        add("dot", 128, 128, CGSize(width: 1, height: 1), drawDot)
        add("spark", 128, 32, CGSize(width: 4, height: 1), drawSpark)
        add("smoke", 128, 128, CGSize(width: 1, height: 1), drawSmoke)
        add("ring", 256, 256, CGSize(width: 1, height: 1), drawRing)
        add("flare", 256, 256, CGSize(width: 1, height: 1), drawFlare)
        add("beam", 64, 64, CGSize(width: 1, height: 1), drawBeam)
        add("bolt", 128, 48, CGSize(width: 8, height: 3), drawBolt)
        add("reticle", 160, 160, CGSize(width: 100, height: 100), drawReticle)
        for i in 0..<4 {
            add("debris\(i)", 96, 96, CGSize(width: 20, height: 20)) { ctx in drawDebris(ctx, seed: i) }
        }
        add("logo", 2200, 520, CGSize(width: 1100, height: 260), drawLogo)
        add("vignetteBar", 256, 64, CGSize(width: 1, height: 1), drawBar)
        RetroArt.register(add)
    }

    // MARK: Effects

    static func drawDot(_ ctx: CGContext) {
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0.5), rgb(1, 1, 1, 0.12), rgb(1, 1, 1, 0)], center: CGPoint(x: 0.5, y: 0.5),
               radius: 0.5, locations: [0, 0.2, 0.55, 1])
    }

    static func drawSpark(_ ctx: CGContext) {
        ctx.saveGState()
        ctx.scaleBy(x: 1, y: 0.25)
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0.4), rgb(1, 1, 1, 0)], center: CGPoint(x: 2, y: 2), radius: 2, locations: [0, 0.3, 1])
        ctx.restoreGState()
    }

    static func drawSmoke(_ ctx: CGContext) {
        var r = SplitMix(seed: 7)
        for _ in 0..<26 {
            let x = 0.5 + (r.unit() - 0.5) * 0.4, y = 0.5 + (r.unit() - 0.5) * 0.4
            let rad = 0.12 + r.unit() * 0.22
            radial(ctx, [rgb(1, 1, 1, 0.22), rgb(1, 1, 1, 0)], center: CGPoint(x: x, y: y), radius: rad)
        }
    }

    static func drawRing(_ ctx: CGContext) {
        radial(ctx, [rgb(1, 1, 1, 0), rgb(1, 1, 1, 0), rgb(1, 1, 1, 0.3), rgb(1, 1, 1, 1), rgb(1, 1, 1, 0)],
               center: CGPoint(x: 0.5, y: 0.5), radius: 0.5, locations: [0, 0.6, 0.82, 0.9, 1])
    }

    static func drawFlare(_ ctx: CGContext) {
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0)], center: CGPoint(x: 0.5, y: 0.5), radius: 0.18)
        for a in [0.0, CGFloat.pi / 2] {
            ctx.saveGState()
            ctx.translateBy(x: 0.5, y: 0.5)
            ctx.rotate(by: a)
            ctx.scaleBy(x: 1, y: 0.04)
            radial(ctx, [rgb(1, 1, 1, 0.9), rgb(1, 1, 1, 0)], center: .zero, radius: 0.5)
            ctx.restoreGState()
        }
    }

    static func drawBeam(_ ctx: CGContext) {
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [rgb(1, 1, 1, 0), rgb(1, 1, 1, 0.35), rgb(1, 1, 1, 1), rgb(1, 1, 1, 0.35), rgb(1, 1, 1, 0)] as CFArray,
                           locations: [0, 0.3, 0.5, 0.7, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 1), options: [])
    }

    static func drawBolt(_ ctx: CGContext) {
        ctx.saveGState()
        ctx.scaleBy(x: 1, y: 3.0 / 8.0)
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0.6), rgb(1, 1, 1, 0)], center: CGPoint(x: 4, y: 4), radius: 4, locations: [0, 0.35, 1])
        ctx.restoreGState()
    }

    static func drawReticle(_ ctx: CGContext) {
        stroke(ctx, circle(50, 50, 30), rgb(1, 1, 1, 0.9), 3)
        for k in 0..<4 {
            let a = CGFloat(k) * .pi / 2
            line(ctx, (50 + cos(a) * 36, 50 + sin(a) * 36), (50 + cos(a) * 46, 50 + sin(a) * 46), rgb(1, 1, 1, 0.9), 4)
        }
        fill(ctx, circle(50, 50, 3), rgb(1, 1, 1))
    }

    static func drawDebris(_ ctx: CGContext, seed: Int) {
        var r = SplitMix(seed: UInt64(seed + 11))
        var pts: [(CGFloat, CGFloat)] = []
        let n = 5 + seed % 3
        for k in 0..<n {
            let a = CGFloat(k) / CGFloat(n) * 2 * .pi + CGFloat(r.unit()) * 0.5
            let rad = 4 + CGFloat(r.unit()) * 5.5
            pts.append((10 + cos(a) * rad, 10 + sin(a) * rad))
        }
        let p = path(pts)
        linear(ctx, p, [steelLight, steelMid, steelDark], CGPoint(x: 3, y: 17), CGPoint(x: 17, y: 3))
        stroke(ctx, p, ink, 0.8)
        if seed % 2 == 0 {
            hazard(ctx, p, from: 2, to: 18, y0: 9, y1: 12, width: 1.5, a: amber, b: hazardDark)
        }
    }

    static func drawBar(_ ctx: CGContext) {
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [rgb(1, 1, 1, 0), rgb(1, 1, 1, 1), rgb(1, 1, 1, 1), rgb(1, 1, 1, 0)] as CFArray,
                           locations: [0, 0.18, 0.82, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 1, y: 0), options: [])
    }

    // MARK: Ship — "Harrier-class" low-level strike craft, side view, nose to the right

    static func drawShip(_ ctx: CGContext) {
        // Ventral fin and weapons pylon (behind the fuselage)
        let pylon = path([(46, 18), (64, 18), (60, 12), (50, 12)])
        fill(ctx, pylon, steelDark)
        let pod = rect(44, 7, 24, 6, r: 3)
        linear(ctx, pod, [steelMid, steelDark], CGPoint(x: 0, y: 13), CGPoint(x: 0, y: 7))
        stroke(ctx, pod, ink, 0.8)
        // Far-side wing
        fill(ctx, path([(40, 26), (70, 26), (52, 40), (36, 40)]), rgb(0.22, 0.24, 0.29))

        // Fuselage
        let body = path([(116, 29), (104, 34), (88, 39), (70, 41), (40, 40), (20, 38), (10, 36), (6, 30), (8, 22),
                         (24, 19), (50, 18), (86, 20), (104, 24)])
        linear(ctx, body, [rgb(0.86, 0.88, 0.92), rgb(0.55, 0.58, 0.64), rgb(0.24, 0.26, 0.31)],
               CGPoint(x: 0, y: 41), CGPoint(x: 0, y: 18), locations: [0, 0.5, 1])
        // Belly shadow
        fill(ctx, path([(10, 24), (50, 19), (86, 21), (104, 25), (86, 25), (50, 23), (12, 27)]), rgb(0.1, 0.11, 0.14, 0.4))
        // Air intake
        let intake = path([(58, 26), (72, 27), (72, 33), (60, 33)])
        fill(ctx, intake, rgb(0.05, 0.05, 0.07))
        stroke(ctx, intake, rgb(0.75, 0.78, 0.84), 0.8)
        // Nose cone
        let nose = path([(116, 29), (104, 34), (98, 33), (98, 25), (104, 24)])
        linear(ctx, nose, [rgb(0.35, 0.36, 0.4), rgb(0.12, 0.12, 0.14)], CGPoint(x: 98, y: 34), CGPoint(x: 116, y: 26))
        // Canopy
        let canopy = path([(96, 34), (88, 42), (74, 44), (66, 41), (72, 38), (88, 37)])
        linear(ctx, canopy, [rgb(0.6, 0.92, 1.0), rgb(0.1, 0.38, 0.6), rgb(0.02, 0.07, 0.14)],
               CGPoint(x: 80, y: 44), CGPoint(x: 84, y: 36), locations: [0, 0.45, 1])
        stroke(ctx, canopy, rgb(0.08, 0.09, 0.12), 1)
        line(ctx, (80, 43.4), (82, 37.4), rgb(0.08, 0.09, 0.12), 0.9)
        fill(ctx, path([(86, 41), (90, 39.5), (78, 42.5), (74, 42.5)]), rgb(1, 1, 1, 0.7))
        // Tail fin
        let fin = path([(10, 36), (24, 38), (16, 54), (6, 55), (6, 52)])
        linear(ctx, fin, [rgb(0.8, 0.82, 0.86), rgb(0.35, 0.37, 0.42)], CGPoint(x: 6, y: 55), CGPoint(x: 24, y: 36))
        stroke(ctx, fin, ink, 1.1)
        fill(ctx, path([(9, 50), (15, 50.5), (13, 54), (7, 54)]), rgb(0.85, 0.25, 0.1))
        // Near-side swept wing
        let wing = path([(36, 28), (72, 28), (58, 20), (34, 10), (26, 10), (30, 22)])
        linear(ctx, wing, [rgb(0.72, 0.74, 0.8), rgb(0.3, 0.32, 0.38)], CGPoint(x: 40, y: 28), CGPoint(x: 30, y: 10))
        stroke(ctx, wing, ink, 1.1)
        fill(ctx, path([(30, 11), (35, 11), (37, 16), (31, 16)]), amber)
        line(ctx, (40, 26), (56, 21), rgb(0, 0, 0, 0.35), 0.6)
        // Tail plane
        let tp = path([(8, 30), (26, 30), (20, 25), (4, 24)])
        linear(ctx, tp, [steelLight, steelDark], CGPoint(x: 0, y: 30), CGPoint(x: 0, y: 24))
        stroke(ctx, tp, ink, 0.9)
        // Exhaust nozzle
        let noz = path([(8, 22), (8, 36), (3, 34), (2, 24)])
        linear(ctx, noz, [rgb(0.4, 0.38, 0.36), rgb(0.12, 0.11, 0.1)], CGPoint(x: 8, y: 36), CGPoint(x: 2, y: 22))
        stroke(ctx, noz, ink, 1)
        // Panel lines and markings
        let seam = rgb(0.08, 0.09, 0.12, 0.5)
        line(ctx, (40, 38), (40, 20), seam, 0.6)
        line(ctx, (86, 38), (86, 21), seam, 0.6)
        line(ctx, (24, 37), (24, 20), seam, 0.6)
        fill(ctx, rect(44, 31, 10, 4, r: 1), amber)
        rivets(ctx, [(30, 33), (48, 36), (92, 30), (62, 22)], r: 0.9)
        stroke(ctx, body, rgb(0.06, 0.07, 0.09), 1.4)
        line(ctx, (104, 34), (88, 38.6), rgb(1, 1, 1, 0.55), 0.8)
    }

    static func drawShipLights(_ ctx: CGContext) {
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0)], center: CGPoint(x: 80, y: 40), radius: 7)
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0)], center: CGPoint(x: 3, y: 29), radius: 8)
    }

    // MARK: Ground-to-air rocket on its rail

    static func drawRocket(_ ctx: CGContext) {
        // Fins
        for s: CGFloat in [-1, 1] {
            let fin = path([(20 + s * 6, 26), (20 + s * 15, 10), (20 + s * 15, 2), (20 + s * 6, 8)])
            linear(ctx, fin, [rgb(0.75, 0.2, 0.12), rgb(0.4, 0.08, 0.05)], CGPoint(x: 20 + s * 15, y: 26), CGPoint(x: 20, y: 2))
            stroke(ctx, fin, ink, 1)
        }
        // Body
        let body = path([(14, 6), (26, 6), (26, 70), (24, 82), (20, 96), (16, 82), (14, 70)])
        linear(ctx, body, [rgb(0.45, 0.47, 0.52), rgb(0.92, 0.93, 0.95), rgb(0.62, 0.64, 0.68), rgb(0.25, 0.26, 0.3)],
               CGPoint(x: 14, y: 0), CGPoint(x: 26, y: 0), locations: [0, 0.35, 0.65, 1])
        // Warhead band and stripes
        hazard(ctx, rect(14, 58, 12, 7), from: 14, to: 26, y0: 58, y1: 65, width: 2.5, a: amber, b: hazardDark)
        fill(ctx, path([(14, 70), (26, 70), (24, 82), (20, 96), (16, 82)]), rgb(0.78, 0.18, 0.1, 0.85))
        fill(ctx, rect(14, 30, 12, 3), rgb(0.1, 0.1, 0.12))
        fill(ctx, rect(14, 44, 12, 2), rgb(0.1, 0.1, 0.12))
        stroke(ctx, body, ink, 1.2)
        line(ctx, (17, 10), (17, 66), rgb(1, 1, 1, 0.5), 0.8)
        // Nozzle
        let noz = path([(15, 6), (25, 6), (27, 0), (13, 0)])
        linear(ctx, noz, [rgb(0.3, 0.3, 0.32), rgb(0.08, 0.08, 0.09)], CGPoint(x: 0, y: 6), CGPoint(x: 0, y: 0))
        stroke(ctx, noz, ink, 0.8)
        // Front fin
        let ff = path([(14, 38), (26, 38), (20, 50)])
        fill(ctx, ff, rgb(0.55, 0.12, 0.08))
        stroke(ctx, ff, ink, 0.8)
    }

    static func drawPad(_ ctx: CGContext) {
        let base = path([(2, 0), (58, 0), (52, 8), (8, 8)])
        linear(ctx, base, [rgb(0.45, 0.45, 0.48), rgb(0.15, 0.15, 0.17)], CGPoint(x: 0, y: 8), CGPoint(x: 0, y: 0))
        hazard(ctx, rect(8, 2, 44, 4), from: 8, to: 52, y0: 2, y1: 6, width: 3, a: amber, b: hazardDark)
        stroke(ctx, base, ink, 1)
        for s: CGFloat in [-1, 1] {
            let arm = path([(30 + s * 9, 8), (30 + s * 12, 8), (30 + s * 12, 19), (30 + s * 9, 17)])
            linear(ctx, arm, [steelLight, steelDark], CGPoint(x: 0, y: 19), CGPoint(x: 0, y: 8))
            stroke(ctx, arm, ink, 0.8)
        }
    }

    // MARK: Fuel depot — horizontal pressure tank on a cradle

    static func drawDepot(_ ctx: CGContext) {
        // Cradle legs
        for x: CGFloat in [24, 96] {
            let leg = path([(x - 10, 0), (x + 10, 0), (x + 6, 16), (x - 6, 16)])
            linear(ctx, leg, [steelMid, steelDark], CGPoint(x: 0, y: 16), CGPoint(x: 0, y: 0))
            stroke(ctx, leg, ink, 1)
        }
        fill(ctx, rect(6, 0, 108, 4), rgb(0.12, 0.12, 0.14))
        // Tank: faceted, flat-ended
        let tank = path([(14, 14), (106, 14), (114, 22), (114, 46), (106, 54), (14, 54), (6, 46), (6, 22)])
        ctx.saveGState()
        ctx.addPath(tank)
        ctx.clip()
        ctx.setFillColor(rgb(0.58, 0.64, 0.6)); ctx.fill(CGRect(x: 0, y: 0, width: 120, height: 60))
        ctx.setFillColor(rgb(0.78, 0.84, 0.8)); ctx.fill(CGRect(x: 0, y: 34, width: 120, height: 14))
        ctx.setFillColor(rgb(0.36, 0.4, 0.38)); ctx.fill(CGRect(x: 0, y: 14, width: 120, height: 10))
        ctx.restoreGState()
        // Bands, stencil and valve
        for x: CGFloat in [28, 92] {
            hazard(ctx, rect(x - 4, 14, 8, 40), from: x - 4, to: x + 4, y0: 14, y1: 54, width: 3, a: amber, b: hazardDark)
        }
        text(ctx, "FUEL", at: CGPoint(x: 60, y: 29), size: 15, color: rgb(0.08, 0.1, 0.1, 0.9))
        stroke(ctx, tank, ink, 1.6)
        line(ctx, (14, 46), (106, 46), rgb(1, 1, 1, 0.35), 0.8)
        let valve = rect(52, 54, 16, 5, r: 1.5)
        linear(ctx, valve, [steelLight, steelDark], CGPoint(x: 0, y: 59), CGPoint(x: 0, y: 54))
        stroke(ctx, valve, ink, 0.8)
        fill(ctx, rect(46, 57, 28, 2.5, r: 1), rgb(0.75, 0.15, 0.1))
        rivets(ctx, [(10, 34), (110, 34), (60, 18)], r: 1.1)
    }

    // MARK: Radar beacon

    static func drawBeaconMast(_ ctx: CGContext) {
        let hut = rect(8, 0, 44, 22, r: 2)
        linear(ctx, hut, [rgb(0.55, 0.56, 0.6), rgb(0.2, 0.2, 0.23)], CGPoint(x: 8, y: 22), CGPoint(x: 52, y: 0))
        stroke(ctx, hut, ink, 1.2)
        fill(ctx, rect(14, 8, 10, 7, r: 1), rgb(0.08, 0.06, 0.04))
        hazard(ctx, rect(8, 0, 44, 4), from: 8, to: 52, y0: 0, y1: 4, width: 3, a: amber, b: hazardDark)
        // Lattice mast
        line(ctx, (26, 22), (29, 58), steelDark, 2)
        line(ctx, (34, 22), (31, 58), steelDark, 2)
        for y in stride(from: CGFloat(26), to: 56, by: 7) {
            line(ctx, (26.5 + (y - 22) * 0.08, y), (33.5 - (y - 22) * 0.08, y + 5), steelMid, 1)
        }
        fill(ctx, circle(30, 59, 3), steelMid)
        fill(ctx, circle(30, 76, 2.2), rgb(0.25, 0.05, 0.05))
        line(ctx, (30, 59), (30, 74), steelDark, 1.2)
    }

    static func drawDish(_ ctx: CGContext) {
        // Parabolic dish seen edge-on, drawn as a crescent with a feed horn
        let dish = CGMutablePath()
        dish.move(to: CGPoint(x: 6, y: 44))
        dish.addQuadCurve(to: CGPoint(x: 6, y: 6), control: CGPoint(x: 34, y: 25))
        dish.addQuadCurve(to: CGPoint(x: 6, y: 44), control: CGPoint(x: 24, y: 25))
        dish.closeSubpath()
        linear(ctx, dish, [rgb(0.92, 0.93, 0.95), rgb(0.45, 0.47, 0.52)], CGPoint(x: 6, y: 44), CGPoint(x: 30, y: 6))
        stroke(ctx, dish, ink, 1.1)
        line(ctx, (28, 25), (44, 25), steelDark, 1.6)
        line(ctx, (12, 38), (44, 25), steelMid, 0.9)
        line(ctx, (12, 12), (44, 25), steelMid, 0.9)
        fill(ctx, rect(42, 22, 6, 6, r: 1), steelDark)
    }

    // MARK: Interceptor drone

    static func drawDrone(_ ctx: CGContext) {
        // Rotor housings above and below
        for y: CGFloat in [44, 10] {
            let r = rect(14, y, 52, 6, r: 3)
            linear(ctx, r, [steelLight, steelDark], CGPoint(x: 0, y: y + 6), CGPoint(x: 0, y: y))
            stroke(ctx, r, ink, 0.9)
        }
        // Angular body
        let body = path([(4, 30), (16, 44), (52, 46), (76, 34), (76, 26), (52, 14), (16, 16)])
        linear(ctx, body, [rgb(0.55, 0.22, 0.24), rgb(0.32, 0.1, 0.12), rgb(0.12, 0.04, 0.05)],
               CGPoint(x: 10, y: 46), CGPoint(x: 70, y: 14), locations: [0, 0.5, 1])
        stroke(ctx, body, ink, 1.4)
        // Armour chevrons
        fill(ctx, path([(20, 40), (46, 41), (40, 36), (22, 35)]), rgb(0.85, 0.35, 0.3, 0.5))
        hazard(ctx, path([(52, 16), (70, 25), (66, 26), (50, 19)]), from: 48, to: 72, y0: 15, y1: 27, width: 2.5, a: amber, b: hazardDark)
        // Sensor socket
        fill(ctx, circle(58, 30, 8), rgb(0.05, 0.02, 0.02))
        stroke(ctx, circle(58, 30, 8), rgb(0.75, 0.75, 0.8), 1.2)
        // Antenna and gun
        line(ctx, (30, 46), (24, 56), steelMid, 1.2)
        fill(ctx, rect(66, 28, 12, 3, r: 1), steelDark)
        rivets(ctx, [(24, 30), (36, 22), (36, 38)], r: 1.1)
    }

    static func drawDroneEye(_ ctx: CGContext) {
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0.5), rgb(1, 1, 1, 0)], center: CGPoint(x: 58, y: 30), radius: 10,
               locations: [0, 0.4, 1])
    }

    // MARK: Meteor

    static func drawMeteor(_ ctx: CGContext) {
        var r = SplitMix(seed: 41)
        var pts: [(CGFloat, CGFloat)] = []
        for k in 0..<13 {
            let a = CGFloat(k) / 13 * 2 * .pi
            let rad = 36 + CGFloat(r.unit()) * 11
            pts.append((50 + cos(a) * rad, 50 + sin(a) * rad))
        }
        let rock = path(pts)
        linear(ctx, rock, [rgb(0.55, 0.48, 0.42), rgb(0.3, 0.25, 0.22), rgb(0.1, 0.08, 0.07)],
               CGPoint(x: 20, y: 85), CGPoint(x: 80, y: 15), locations: [0, 0.45, 1])
        ctx.saveGState()
        ctx.addPath(rock)
        ctx.clip()
        for _ in 0..<9 {
            let cx = 20 + CGFloat(r.unit()) * 60, cy = 20 + CGFloat(r.unit()) * 60, cr = 4 + CGFloat(r.unit()) * 8
            radial(ctx, [rgb(0.05, 0.04, 0.03, 0.6), rgb(0.05, 0.04, 0.03, 0)], center: CGPoint(x: cx + cr * 0.2, y: cy - cr * 0.2), radius: cr)
            stroke(ctx, circle(cx, cy, cr), rgb(0.75, 0.65, 0.55, 0.3), 1)
        }
        // Heated leading face
        radial(ctx, [rgb(1, 0.5, 0.15, 0.55), rgb(1, 0.3, 0.05, 0)], center: CGPoint(x: 14, y: 50), radius: 46)
        ctx.restoreGState()
        stroke(ctx, rock, ink, 1.6)
    }

    // MARK: Command core — the fortress target

    static func drawCore(_ ctx: CGContext) {
        // Bunker plinth
        let plinth = path([(0, 0), (200, 0), (186, 30), (14, 30)])
        linear(ctx, plinth, [rgb(0.42, 0.42, 0.46), rgb(0.14, 0.14, 0.16)], CGPoint(x: 0, y: 30), CGPoint(x: 0, y: 0))
        hazard(ctx, path([(8, 3), (192, 3), (189, 9), (11, 9)]), from: 0, to: 200, y0: 3, y1: 9, width: 6, a: amber, b: hazardDark)
        stroke(ctx, plinth, ink, 1.5)
        // Buttresses
        for s: CGFloat in [-1, 1] {
            let b = path([(100 + s * 70, 30), (100 + s * 44, 30), (100 + s * 34, 96), (100 + s * 42, 96)])
            linear(ctx, b, [rgb(0.5, 0.52, 0.56), rgb(0.18, 0.19, 0.22)], CGPoint(x: 100 + s * 70, y: 96), CGPoint(x: 100, y: 30))
            stroke(ctx, b, ink, 1.2)
        }
        // Central tower
        let tower = path([(66, 30), (134, 30), (128, 118), (112, 136), (88, 136), (72, 118)])
        linear(ctx, tower, [rgb(0.7, 0.72, 0.76), rgb(0.36, 0.38, 0.43), rgb(0.15, 0.16, 0.19)],
               CGPoint(x: 66, y: 120), CGPoint(x: 134, y: 30), locations: [0, 0.5, 1])
        for k in 0..<6 {
            let y = 42 + CGFloat(k) * 13
            line(ctx, (69 + CGFloat(k) * 0.4, y), (131 - CGFloat(k) * 0.4, y), rgb(0, 0, 0, 0.3), 1)
        }
        stroke(ctx, tower, ink, 1.6)
        // Core chamber window
        let win = path([(86, 56), (114, 56), (118, 80), (110, 104), (90, 104), (82, 80)])
        linear(ctx, win, [rgb(0.25, 0.08, 0.1), rgb(0.06, 0.02, 0.03)], CGPoint(x: 0, y: 104), CGPoint(x: 0, y: 56))
        stroke(ctx, win, rgb(0.85, 0.85, 0.9), 1.8)
        for y: CGFloat in [68, 80, 92] { line(ctx, (84, y), (116, y), rgb(0.1, 0.1, 0.12), 1.4) }
        // Antenna array
        line(ctx, (100, 136), (100, 158), steelMid, 2.4)
        line(ctx, (90, 146), (110, 146), steelMid, 1.6)
        line(ctx, (93, 152), (107, 152), steelMid, 1.4)
        fill(ctx, circle(100, 158, 2.4), rgb(0.3, 0.05, 0.05))
        // Side gun casemates
        for s: CGFloat in [-1, 1] {
            let cm = rect(100 + s * 78 - 12, 30, 24, 18, r: 3)
            linear(ctx, cm, [steelLight, steelDark], CGPoint(x: 0, y: 48), CGPoint(x: 0, y: 30))
            stroke(ctx, cm, ink, 1)
            fill(ctx, rect(100 + s * 78 - 5, 38, 10, 4, r: 1), rgb(0.08, 0.04, 0.04))
        }
        rivets(ctx, [(76, 36), (124, 36), (80, 112), (120, 112)], r: 1.6)
    }

    static func drawCoreGlow(_ ctx: CGContext) {
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0.5), rgb(1, 1, 1, 0)], center: CGPoint(x: 100, y: 80), radius: 34,
               locations: [0, 0.4, 1])
        fill(ctx, path([(90, 60), (110, 60), (113, 80), (107, 100), (93, 100), (87, 80)]), rgb(1, 1, 1, 0.9))
        radial(ctx, [rgb(1, 1, 1, 1), rgb(1, 1, 1, 0)], center: CGPoint(x: 100, y: 158), radius: 6)
        for s: CGFloat in [-1, 1] { fill(ctx, rect(100 + s * 78 - 4, 39, 8, 2, r: 1), rgb(1, 1, 1, 0.8)) }
    }

    static func drawCoreRuin(_ ctx: CGContext) {
        let rubble = path([(0, 0), (200, 0), (190, 18), (160, 34), (140, 26), (124, 58), (106, 40), (92, 64), (78, 36),
                           (58, 44), (40, 26), (16, 22)])
        linear(ctx, rubble, [rgb(0.25, 0.23, 0.22), rgb(0.06, 0.05, 0.05)], CGPoint(x: 0, y: 64), CGPoint(x: 0, y: 0))
        stroke(ctx, rubble, ink, 1.5)
        radial(ctx, [rgb(1, 0.45, 0.1, 0.9), rgb(1, 0.2, 0.05, 0)], center: CGPoint(x: 100, y: 16), radius: 34)
    }

    static func drawBomb(_ ctx: CGContext) {
        let body = path([(6, 10), (12, 15), (30, 15), (38, 10), (30, 5), (12, 5)])
        linear(ctx, body, [rgb(0.55, 0.58, 0.5), rgb(0.2, 0.22, 0.18)], CGPoint(x: 0, y: 15), CGPoint(x: 0, y: 5))
        stroke(ctx, body, ink, 1)
        fill(ctx, path([(2, 3), (10, 7), (10, 13), (2, 17)]), rgb(0.3, 0.32, 0.28))
        fill(ctx, rect(24, 5, 3, 10), amber)
    }

    // MARK: Logo

    static func drawLogo(_ ctx: CGContext) {
        let font = CTFontCreateWithName("AvenirNextCondensed-HeavyItalic" as CFString, 180, nil)
        let attr = NSAttributedString(string: "ROCKET RAID", attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTKernAttributeName as String): 10
        ])
        let line = CTLineCreateWithAttributedString(attr)
        let w = CTLineGetTypographicBounds(line, nil, nil, nil)
        let origin = CGPoint(x: (1100 - CGFloat(w)) / 2 + 5, y: 80)
        // Speed streaks behind the letters
        for k in 0..<6 {
            let y = 100 + CGFloat(k) * 18
            let len = 260 + CGFloat(k % 3) * 120
            let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                               colors: [rgb(1, 0.5, 0.15, 0), rgb(1, 0.55, 0.2, 0.55)] as CFArray, locations: nil)!
            ctx.saveGState()
            ctx.clip(to: CGRect(x: 0, y: y, width: len, height: 6))
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: len, y: 0), options: [])
            ctx.restoreGState()
        }
        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.setLineJoin(.round)
        ctx.setTextDrawingMode(.stroke)
        ctx.setLineWidth(18)
        ctx.setStrokeColor(rgb(1, 0.45, 0.1, 0.35))
        ctx.textPosition = origin
        CTLineDraw(line, ctx)
        ctx.setLineWidth(8)
        ctx.setStrokeColor(rgb(0.08, 0.03, 0.02, 1))
        ctx.textPosition = origin
        CTLineDraw(line, ctx)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.setTextDrawingMode(.clip)
        ctx.textPosition = origin
        CTLineDraw(line, ctx)
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                           colors: [rgb(1, 1, 0.92), rgb(1, 0.85, 0.4), rgb(1, 0.45, 0.12), rgb(0.7, 0.12, 0.08), rgb(1, 0.6, 0.3)] as CFArray,
                           locations: [0, 0.35, 0.55, 0.75, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 215), end: CGPoint(x: 0, y: 80), options: [])
        ctx.setFillColor(rgb(0.15, 0.03, 0.02, 0.45))
        for k in 0..<5 { ctx.fill(CGRect(x: 0, y: 102 + CGFloat(k) * 8, width: 1100, height: 2.2)) }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.setTextDrawingMode(.stroke)
        ctx.setLineWidth(1.6)
        ctx.setStrokeColor(rgb(1, 1, 1, 0.7))
        ctx.textPosition = origin
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}

/// Tiny deterministic generator for art.
struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 &+ 1 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}
