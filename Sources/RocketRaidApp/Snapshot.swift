import AppKit
import BBCFrame
import ImageIO
import Metal
import RocketRaidCore
import UniformTypeIdentifiers

/// Renders staged scenes to PNG files without opening a window (`RocketRaidApp --snapshot <dir>`).
enum Snapshot {
    static func run(outputDirectory: String) {
        guard let device = MTLCreateSystemDefaultDevice(), let renderer = Renderer(device: device) else {
            print("snapshot: no Metal device")
            return
        }
        let dir = URL(fileURLWithPath: outputDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let audio = AudioEngine()
        audio.masterMuted = true
        let input = InputManager()
        let scene = GameScene(renderer: renderer, audio: audio, input: input)
        // The BBC frame at 2x: a 2048 x 1536 picture over the 128-pixel strip.
        let points = FrameLayout.logical
        let px = (w: 2048, h: 1664)
        let layout = FrameLayout.fit(points)
        scene.debugSetView(layout.picture.size, pixelHeight: layout.picture.height * 2)
        scene.stripRect = layout.strip
        scene.hostViewSize = points
        let frame = FrameData()

        func shoot(_ name: String) {
            scene.buildFrame(frame)
            frame.picturePx = layout.picturePixels(viewSize: points, targetWidth: px.w, targetHeight: px.h)
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: renderer.outputFormat, width: px.w, height: px.h, mipmapped: false)
            d.usage = [.renderTarget, .shaderRead]
            d.storageMode = .shared
            guard let tex = device.makeTexture(descriptor: d), let cb = renderer.queue.makeCommandBuffer() else { return }
            renderer.render(frame, to: tex, commandBuffer: cb)
            cb.commit()
            cb.waitUntilCompleted()
            var bytes = [UInt8](repeating: 0, count: px.w * px.h * 4)
            tex.getBytes(&bytes, bytesPerRow: px.w * 4, from: MTLRegionMake2D(0, 0, px.w, px.h), mipmapLevel: 0)
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
            guard let ctx = CGContext(data: &bytes, width: px.w, height: px.h, bitsPerComponent: 8, bytesPerRow: px.w * 4, space: cs,
                                      bitmapInfo: info), let img = ctx.makeImage() else { return }
            let url = dir.appendingPathComponent(name + ".png")
            if let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
                CGImageDestinationAddImage(dest, img, nil)
                CGImageDestinationFinalize(dest)
            }
            print("wrote \(url.path)")
        }

        scene.debugAdvanceTitle(2.5)
        shoot("00_title")
        scene.pressKey(5)
        shoot("07_high_scores")
        scene.pressKey(6)
        shoot("08_controls")
        scene.pressKey(7)
        shoot("09_briefing")
        scene.displayMode = .micro
        shoot("10_briefing_micro")
        scene.pressKey(7)
        shoot("10_title_micro")
        scene.displayMode = .modern

        // Each sector part-way through, firing and bombing
        let progress = [0.3, 0.4, 0.35, 0.45, 0.4, 0.82]
        for (i, p) in progress.enumerated() {
            scene.startGame(at: i)
            scene.currentGame?.debugJump(toSector: i, progress: p)
            scene.debugPump(input: InputState(move: Vec2(0.2, 0.1), fire: true, bomb: true), seconds: 1.4)
            if scene.currentGame?.phase != .playing {
                scene.startGame(at: i)
                scene.currentGame?.debugJump(toSector: i, progress: p)
                scene.debugPump(input: InputState(fire: true), seconds: 0.5)
            }
            shoot(String(format: "%02d_sector_%d", i + 1, i + 1))
        }
        scene.displayMode = .micro
        shoot("11_micro")
        scene.displayMode = .modern
        scene.debugSetScreen(.paused)
        shoot("12_pause")
        scene.debugSetScreen(.initials)
        shoot("13_initials")
    }
}
