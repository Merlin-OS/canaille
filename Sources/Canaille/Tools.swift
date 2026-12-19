import AppKit

/// Outils de développement : `--selftest` et `--render`.
@MainActor
enum Tools {
    /// Joue chaque bêtise en accéléré, sans rien afficher ni toucher à la souris.
    static func selfTest() -> Int32 {
        var failures = 0
        func check(_ ok: Bool, _ name: String) {
            print(ok ? "ok    \(name)" : "ÉCHEC \(name)")
            if !ok { failures += 1 }
        }
        func play(_ troll: Troll, on stage: Stage) -> Bool {
            defer { troll.finish(stage) }
            for _ in 0..<(120 * 60) {
                if troll.update(stage, dt: 1.0 / 60) { return true }
                stage.update(dt: 1.0 / 60)
            }
            return false
        }
        let stage = Stage(simulated: true)
        check(play(Wander(), on: stage), "balade")
        for _ in 0..<5 {
            for entry in TrollCatalog.all { check(play(entry.make(), on: stage), entry.id) }
        }
        for _ in 0..<(6 * 60) { stage.update(dt: 1.0 / 60) }
        check(!stage.cubs.isEmpty, "les bébés sortent des poubelles")
        for _ in 0..<(110 * 60) { stage.update(dt: 1.0 / 60) }
        check(stage.cubs.isEmpty, "les bébés repartent")
        check(Set(TrollCatalog.all.map(\.id)).count == TrollCatalog.all.count, "identifiants uniques")
        check(NSSound(data: Chatter.wav(pitch: 1)) != nil, "son lisible")
        return failures == 0 ? 0 : 1
    }

    /// Dessine l'icône carrée dans un PNG.
    static func render(to path: String, pixels: Int = 1024) -> Int32 {
        guard let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 1 }
        let s = CGFloat(pixels)
        ctx.addPath(CGPath(roundedRect: CGRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8),
                           cornerWidth: s * 0.18, cornerHeight: s * 0.18, transform: nil))
        ctx.setFillColor(CGColor(srgbRed: 0.36, green: 0.72, blue: 0.78, alpha: 1))
        ctx.fillPath()
        ctx.translateBy(x: s * 0.53, y: s * 0.22)
        ctx.scaleBy(x: s / 150, y: s / 150)
        Raccoon(position: .zero).layer.render(in: ctx)
        guard let image = ctx.makeImage(),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return 1 }
        do { try png.write(to: URL(fileURLWithPath: path)); return 0 } catch { print(error); return 1 }
    }
}
