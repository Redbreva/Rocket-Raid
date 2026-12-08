import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Draws the 1024px app icon from the game's own art (`RocketRaidApp --icon <file.png>`).
enum IconRenderer {
    static func write(to path: String) {
        let size = 1024
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        let S = CGFloat(size)
        let inset: CGFloat = 100
        let tile = CGRect(x: inset, y: inset, width: S - inset * 2, height: S - inset * 2)
        let shape = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: Art.rgb(0, 0, 0, 0.5))
        ctx.addPath(shape)
        ctx.setFillColor(Art.rgb(0.06, 0.02, 0.03))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()

        // Volcanic cavern interior: obsidian-crimson above -> fiery amber-orange trench glow below
        Art.linear(ctx, shape,
                   [Art.rgb(0.078, 0.024, 0.039), Art.rgb(0.239, 0.067, 0.078), Art.rgb(0.620, 0.204, 0.071)],
                   CGPoint(x: inset + 120, y: S - inset), CGPoint(x: S - inset, y: inset + 180),
                   locations: [0, 0.55, 1])

        // Subtle heat haze / trench glow behind the launching rocket
        Art.radial(ctx, [Art.rgb(1.0, 0.48, 0.12, 0.42), Art.rgb(1.0, 0.22, 0.05, 0)],
                   center: CGPoint(x: 735, y: 315), radius: 260)

        // Diagonal heat streaks and floating volcanic embers (no moon, no stars)
        var r = SplitMix(seed: 19)
        for k in 0..<5 {
            let y = 390 + CGFloat(k) * 78
            let x0 = 130 + CGFloat(k % 2) * 55
            Art.stroke(ctx, Art.path([(x0, y), (x0 + 230, y - 42)], close: false),
                       Art.rgb(1, 0.52, 0.18, 0.09), 5)
        }
        for _ in 0..<36 {
            let x = inset + 20 + CGFloat(r.unit()) * (tile.width - 40)
            let y = 260 + CGFloat(r.unit()) * 510
            let rad = 2.0 + CGFloat(r.unit()) * 3.5
            ctx.setFillColor(Art.rgb(1.0, 0.55 + CGFloat(r.unit()) * 0.35, 0.18, 0.45 + CGFloat(r.unit()) * 0.45))
            ctx.fillEllipse(in: CGRect(x: x, y: y, width: rad, height: rad))
        }

        // Cavern floor with flat pad & FUEL depot ledges and fiery orange/amber rim glow
        let floorRidge: [(CGFloat, CGFloat)] = [
            (inset, 270), (162, 242), (282, 242), (312, 240), (508, 240),
            (558, 200), (635, 255), (735, 236), (822, 315), (S - inset, 265)
        ]
        var floorPts: [(CGFloat, CGFloat)] = [(inset, inset)]
        floorPts.append(contentsOf: floorRidge)
        floorPts.append((S - inset, inset))
        let floorPoly = Art.path(floorPts)
        Art.linear(ctx, floorPoly, [Art.rgb(0.28, 0.14, 0.10), Art.rgb(0.08, 0.04, 0.04)],
                   CGPoint(x: 0, y: 315), CGPoint(x: 0, y: inset))
        let floorEdge = Art.path(floorRidge, close: false)
        Art.stroke(ctx, floorEdge, Art.rgb(1.0, 0.32, 0.08, 0.28), 28)
        Art.stroke(ctx, floorEdge, Art.rgb(1.0, 0.54, 0.12, 0.78), 11)
        Art.stroke(ctx, floorEdge, Art.rgb(1.0, 0.86, 0.45), 3.5)

        // Cavern ceiling overhanging rock mass with matching fiery amber rim glow
        let ceilingRidge: [(CGFloat, CGFloat)] = [
            (inset, 778), (218, 742), (336, 806), (470, 738), (602, 798), (735, 754), (840, 792), (S - inset, 758)
        ]
        var ceilPts: [(CGFloat, CGFloat)] = [(inset, S - inset)]
        ceilPts.append(contentsOf: ceilingRidge)
        ceilPts.append((S - inset, S - inset))
        let ceilPoly = Art.path(ceilPts)
        Art.linear(ctx, ceilPoly, [Art.rgb(0.06, 0.03, 0.04), Art.rgb(0.24, 0.12, 0.11)],
                   CGPoint(x: 0, y: S - inset), CGPoint(x: 0, y: 738))
        let ceilEdge = Art.path(ceilingRidge, close: false)
        Art.stroke(ctx, ceilEdge, Art.rgb(1.0, 0.30, 0.08, 0.28), 28)
        Art.stroke(ctx, ceilEdge, Art.rgb(1.0, 0.52, 0.12, 0.78), 11)
        Art.stroke(ctx, ceilEdge, Art.rgb(1.0, 0.84, 0.44), 3.5)

        // Background pad + poised rocket on the left shelf
        ctx.saveGState()
        ctx.translateBy(x: 175, y: 242)
        ctx.scaleBy(x: 1.55, y: 1.55)
        Art.drawPad(ctx)
        ctx.restoreGState()
        ctx.saveGState()
        ctx.translateBy(x: 190.5, y: 254)
        ctx.scaleBy(x: 1.55, y: 1.55)
        Art.drawRocket(ctx)
        ctx.restoreGState()

        // Iconic FUEL depot on the central cavern ledge
        ctx.saveGState()
        ctx.translateBy(x: 320, y: 240)
        ctx.scaleBy(x: 1.5, y: 1.5)
        Art.drawDepot(ctx)
        ctx.restoreGState()

        // Foreground climbing rocket on the right trench with fierce ignition plume
        Art.radial(ctx, [Art.rgb(1.0, 0.96, 0.78, 0.98), Art.rgb(1.0, 0.52, 0.10, 0.75), Art.rgb(1.0, 0.20, 0.04, 0)],
                   center: CGPoint(x: 735, y: 292), radius: 105, locations: [0, 0.45, 1])
        Art.radial(ctx, [Art.rgb(1.0, 0.85, 0.35, 0.95), Art.rgb(1.0, 0.35, 0.06, 0)],
                   center: CGPoint(x: 735, y: 255), radius: 60)
        ctx.saveGState()
        ctx.translateBy(x: 675, y: 295)
        ctx.scaleBy(x: 3.0, y: 3.0)
        Art.drawRocket(ctx)
        ctx.restoreGState()

        // Curved falling bomb arc from the diving ship down toward the FUEL depot
        let trail = CGMutablePath()
        trail.move(to: CGPoint(x: 300, y: 508))
        trail.addQuadCurve(to: CGPoint(x: 432, y: 342), control: CGPoint(x: 412, y: 502))
        ctx.saveGState()
        ctx.setLineDash(phase: 0, lengths: [12, 12])
        Art.stroke(ctx, trail, Art.rgb(1.0, 0.65, 0.20, 0.55), 5)
        ctx.restoreGState()

        // Falling bomb rotated along the dive arc
        Art.radial(ctx, [Art.rgb(1.0, 0.70, 0.22, 0.45), Art.rgb(1.0, 0.40, 0.10, 0)],
                   center: CGPoint(x: 400, y: 446), radius: 42)
        ctx.saveGState()
        ctx.translateBy(x: 400, y: 446)
        ctx.rotate(by: -0.74)
        ctx.scaleBy(x: 2.0, y: 2.0)
        ctx.translateBy(x: -20, y: -10)
        Art.drawBomb(ctx)
        ctx.restoreGState()

        // Diving low-level strike craft in the upper-left cavern corridor
        Art.radial(ctx, [Art.rgb(0.65, 0.90, 1.0, 0.92), Art.rgb(0.35, 0.68, 1.0, 0)],
                   center: CGPoint(x: 158, y: 605), radius: 85)
        ctx.saveGState()
        ctx.translateBy(x: 145, y: 528)
        ctx.rotate(by: -0.175)
        ctx.scaleBy(x: 3.0, y: 3.0)
        Art.drawShip(ctx)
        ctx.restoreGState()

        ctx.restoreGState()
        Art.stroke(ctx, shape, Art.rgb(1, 0.78, 0.55, 0.16), 4)

        guard let img = ctx.makeImage() else { return }
        let url = URL(fileURLWithPath: path)
        if let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, img, nil)
            CGImageDestinationFinalize(dest)
        }
    }
}
