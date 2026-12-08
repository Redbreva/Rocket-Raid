import CoreGraphics

/// Authentic 1982 BBC Micro Rocket Raid / arcade Scramble 8-bit pixel-art sprites.
enum RetroArt {
    private static let palette: [Character: (UInt8, UInt8, UInt8, UInt8)] = [
        ".": (0, 0, 0, 0),
        "K": (12, 12, 16, 255),
        "W": (255, 255, 255, 255),
        "R": (255, 40, 40, 255),
        "r": (180, 24, 24, 255),
        "G": (40, 255, 76, 255),
        "g": (20, 168, 44, 255),
        "Y": (255, 232, 44, 255),
        "y": (210, 146, 22, 255),
        "B": (42, 132, 255, 255),
        "b": (24, 72, 196, 255),
        "C": (44, 246, 255, 255),
        "c": (20, 164, 200, 255),
        "M": (255, 64, 242, 255),
        "O": (255, 146, 36, 255),
    ]

    private static func drawPixels(_ ctx: CGContext, rows: [String], canvasW: Int, canvasH: Int) {
        ctx.setAllowsAntialiasing(false)
        ctx.setShouldAntialias(false)
        ctx.interpolationQuality = .none
        let h = rows.count
        let w = rows.first?.count ?? 0
        guard w > 0, h > 0 else { return }
        let cw = CGFloat(canvasW) / CGFloat(w)
        let ch = CGFloat(canvasH) / CGFloat(h)
        for (ry, row) in rows.enumerated() {
            let y = CGFloat(h - 1 - ry) * ch
            for (rx, chCode) in row.enumerated() {
                guard let px = palette[chCode], px.3 > 0 else { continue }
                ctx.setFillColor(CGColor(
                    srgbRed: CGFloat(px.0) / 255.0,
                    green: CGFloat(px.1) / 255.0,
                    blue: CGFloat(px.2) / 255.0,
                    alpha: CGFloat(px.3) / 255.0
                ))
                ctx.fill(CGRect(x: CGFloat(rx) * cw, y: y, width: cw + 0.02, height: ch + 0.02))
            }
        }
    }

    static func register(_ add: Art.Add) {
        // Player Starfighter facing RIGHT (20x10 -> 120x60px)
        let ship = [
            ".WWW................",
            ".WWWR...............",
            "WWWWWW..............",
            "WWWWCCCCWWWW........",
            "RWWWWWWCCCCCCWWWWW..",
            "WWWWWWWWWWWWWWWWWWWW",
            "RWWWWWWWWWWWWWWWW...",
            ".WWWWWW.............",
            "..RR................",
            "....................",
        ]
        add("retroShip", 120, 60, nil) { ctx in drawPixels(ctx, rows: ship, canvasW: 120, canvasH: 60) }

        // Surface-to-Air Rocket (8x20 -> 48x120px)
        let rocket = [
            "...RR...",
            "..RWRR..",
            "..RWRR..",
            "..WWWW..",
            "..WWWW..",
            "..WRRW..",
            "..WRRW..",
            "..WWWW..",
            "..WWWW..",
            "..WCCW..",
            "..WCCW..",
            "..WWWW..",
            "..WWWW..",
            ".RWWWWR.",
            ".RWYYWR.",
            "RRWYYWRR",
            "R.RRRR.R",
            "..Y..Y..",
            "........",
            "........",
        ]
        add("retroRocket", 48, 120, nil) { ctx in drawPixels(ctx, rows: rocket, canvasW: 48, canvasH: 120) }

        // Launch Pad (16x5 -> 96x30px)
        let pad = [
            ".YYYYYYYYYYYYYY.",
            "YKKKKYYYYYYKKKKY",
            "WWWWWWWWWWWWWWWW",
            "R.R.R.R..R.R.R.R",
            "................",
        ]
        add("retroPad", 96, 30, nil) { ctx in drawPixels(ctx, rows: pad, canvasW: 96, canvasH: 30) }

        // Fuel Depot with crisp BBC primary FUEL emblem (18x10 -> 108x60px)
        let depot = [
            ".MMMMMMMMMMMMMMMM.",
            "MYYYYYYYYYYYYYYYYM",
            "MYWWWWWWWWWWWWWWYM",
            "MYWR.R.W.W.WR.W.YM",
            "MYWRR..W.W.WRRWWYM",
            "MYWR...WWW.WR..WYM",
            "MYWWWWWWWWWWWWWWYM",
            "MCCCCCCCCCCCCCCCCM",
            "KKKKKKKKKKKKKKKKKK",
            "..................",
        ]
        add("retroDepot", 108, 60, nil) { ctx in drawPixels(ctx, rows: depot, canvasW: 108, canvasH: 60) }

        // Radar Beacon Mast (10x14 -> 60x84px)
        let beacon = [
            "....RR....",
            "...YYYY...",
            "....CC....",
            "...WWWW...",
            "..WW..WW..",
            "..WWWWWW..",
            ".WW....WW.",
            ".WWWWWWWW.",
            "WW......WW",
            "WWWWWWWWWW",
            "WW......WW",
            "BBBBBBBBBB",
            "KKKKKKKKKK",
            "..........",
        ]
        add("retroBeacon", 60, 84, nil) { ctx in drawPixels(ctx, rows: beacon, canvasW: 60, canvasH: 84) }

        // Rotating Dish (10x10 -> 60x60px)
        let dish = [
            "....WW....",
            "..WWCCWW..",
            ".WCCWWCCW.",
            "WCWWWWWWCW",
            "WCWWRRWWCW",
            ".WCCCCCCW.",
            "..WWCCWW..",
            "....WW....",
            "..........",
            "..........",
        ]
        add("retroDish", 60, 60, nil) { ctx in drawPixels(ctx, rows: dish, canvasW: 60, canvasH: 60) }

        // Hunter Drone / UFO (14x10 -> 84x60px)
        let drone = [
            "...YYYYYYYY...",
            "......YY......",
            "...MMMMMMMM...",
            ".MMCCCCCCCCMM.",
            "MMCCWWMMWWCCMM",
            "MMMMMMMMMMMMMM",
            ".MMGGGGGGGGMM.",
            "...YYYYYYYY...",
            "......YY......",
            "..............",
        ]
        add("retroDrone", 84, 60, nil) { ctx in drawPixels(ctx, rows: drone, canvasW: 84, canvasH: 60) }

        // Fireball / Meteor (12x12 -> 72x72px)
        let meteor = [
            "...O..OO....",
            "..OOOOYYOO..",
            ".OYYWWWWYYO.",
            "OOYWWWWWWYOO",
            "OYWWYYYYWWYO",
            "OYWWYRRWWYYO",
            "OOYWWWWWWYOO",
            ".OYYWWWWYYO.",
            "..OOYYYYOO..",
            "....OOOO....",
            "............",
            "............",
        ]
        add("retroMeteor", 72, 72, nil) { ctx in drawPixels(ctx, rows: meteor, canvasW: 72, canvasH: 72) }

        // Command Core + Ruin (24x18 -> 192x144px)
        let core = [
            "........RRRRRRRR........",
            ".......RYYYYYYYYR.......",
            "......RYYWWWWWWYYR......",
            ".....RCCWWWWWWWWCCR.....",
            "....CCCCRRRRRRRRCCCC....",
            "...CCCCCCRWYYWRCCCCCC...",
            "..CCWWWWCRWYYWRCCWWWWC..",
            ".CCWRRRRWCRRRRWCWRRRRWC.",
            "CCWRYYYYWWCCCCWWRYYYYWCC",
            "WWWWWWWWWWWWWWWWWWWWWWWW",
            "WYYWYYWYYWYYWYYWYYWYYWYY",
            "RRRRRRRRRRRRRRRRRRRRRRRR",
            "WWWWCCWWWWCCWWWWCCWWWWWW",
            "WCCCCCCCCCCCCCCCCCCCCCCW",
            "YYYYYYYYYYYYYYYYYYYYYYYY",
            "RRRRRRRRRRRRRRRRRRRRRRRR",
            "WWWWWWWWWWWWWWWWWWWWWWWW",
            "........................",
        ]
        let coreRuin = [
            "........................",
            "........................",
            "........................",
            "........................",
            "........................",
            "........................",
            "........................",
            "........................",
            "...r............r.......",
            "..rOr....rr....rYr......",
            ".rWWWW..rYYr..WWWW......",
            "RRRRrR..rRRr..rRRRRr....",
            "WYYWWrrWWWWrrWWWWYYWW...",
            "RRRRRRRRRRRRRRRRRRRRRRR.",
            "YYYYWYYYYWYYYYWYYYYWYYYY",
            "RRRRRRRRRRRRRRRRRRRRRRRR",
            "WWWWWWWWWWWWWWWWWWWWWWWW",
            "........................",
        ]
        add("retroCore", 192, 144, nil) { ctx in drawPixels(ctx, rows: core, canvasW: 192, canvasH: 144) }
        add("retroCoreRuin", 192, 144, nil) { ctx in drawPixels(ctx, rows: coreRuin, canvasW: 192, canvasH: 144) }

        // Bomb (10x5 -> 60x30px)
        let bomb = [
            "RRRR..WWW.",
            ".RRWWWWWWC",
            "WWWWWWWWCC",
            ".RRWWWWWWC",
            "RRRR..WWW.",
        ]
        add("retroBomb", 60, 30, nil) { ctx in drawPixels(ctx, rows: bomb, canvasW: 60, canvasH: 30) }
    }
}
