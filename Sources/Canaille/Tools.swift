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
        check(Chatter.Cry.allCases.allSatisfy { NSSound(data: Chatter.wav(Chatter.notes(for: $0))) != nil }, "cris lisibles")
        testTaps(check)
        check(Hotkeys.describe(Hotkeys.Action.toggle.defaultCombo) == "⌃⌥⌘H", "raccourci défaut : endormir")
        check(Hotkeys.describe(Hotkeys.Action.panel.defaultCombo) == "⌃⌥⌘G", "raccourci défaut : panneau")
        check(Hotkeys.Action.toggle.defaultCombo != Hotkeys.Action.panel.defaultCombo, "raccourcis distincts")
        let entranceStage = Stage(simulated: true)
        check(play(EntranceTroll(), on: entranceStage), "entrée : il sort de la déchirure")
        check(play(MateTroll(), on: entranceStage), "compagne : le troll se termine")
        check(entranceStage.companions.isEmpty, "compagne : elle repart")
        check(play(PaintTroll(), on: entranceStage), "peinture : le troll se termine")
        check(entranceStage.trailColor == nil, "peinture : la couleur se réinitialise")
        check(!Hotkeys.Combo(keyCode: 4, modifiers: 0).isValid, "raccourci sans modificateur refusé")
        check(Hotkeys.carbonModifiers([.command, .option]) == Hotkeys.Combo.ctrlOptCmd & ~UInt32(4096), "modificateurs convertis")
        do { try testHeist(check, play: play) } catch { check(false, "chantier : \(error)") }
        return failures == 0 ? 0 : 1
    }

    private static func testTaps(_ check: (Bool, String) -> Void) {
        func taps(_ signal: (Int) -> Double) -> Int {
            var detector = TapDetector()
            return (0..<1000).filter { detector.feed((0, 0, -1 + signal($0)), now: Double($0) / 200, threshold: 0.06) != nil }.count
        }
        check(taps { Double($0 % 2) * 0.004 } == 0, "tapes : le bruit est ignoré")
        check(taps { 0.5 * sin(Double($0) / 200 * 2) } == 0, "tapes : soulever le Mac est ignoré")
        check(taps { $0 == 500 ? 0.2 : $0 == 502 ? -0.15 : 0 } == 1, "tapes : un choc compte une fois")
    }

    /// Dans un dossier temporaire : le vrai bureau n'est jamais touché.
    private static func testHeist(_ check: (Bool, String) -> Void, play: (Troll, Stage) -> Bool) throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("canaille-\(UUID().uuidString)")
        let desktop = base.appendingPathComponent("Bureau"), support = base.appendingPathComponent("Support")
        try fm.createDirectory(at: desktop.appendingPathComponent("Dossier/Sous-dossier"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        func write(_ name: String, _ text: String) throws {
            try text.write(to: desktop.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
        for i in 0..<30 { try write("photo \(i).png", "\(i)") }
        try write("été \"à: l'eau\" 🏖.txt", "accents")
        try write("sans extension", "x")
        try write(".caché", "secret")
        try write("Dossier/Sous-dossier/fond.txt", "profond")
        try fm.createSymbolicLink(atPath: desktop.appendingPathComponent("lien").path, withDestinationPath: "/nulle/part")
        func snapshot() -> [String: String] {
            var all: [String: String] = [:]
            for path in (try? fm.subpathsOfDirectory(atPath: desktop.path)) ?? [] {
                var info = stat()
                let full = desktop.appendingPathComponent(path).path
                lstat(full, &info)
                all[path] = "\(info.st_ino) \(info.st_mode) \((try? String(contentsOfFile: full, encoding: .utf8)) ?? "-")"
            }
            return all
        }
        func visible() -> [String] { ((try? fm.contentsOfDirectory(atPath: desktop.path)) ?? []).filter { !$0.hasPrefix(".") } }
        let before = snapshot()
        // Une instance neuve à chaque fois, comme après un redémarrage.
        func heist() -> DesktopHeist { DesktopHeist(desktop: desktop, support: support) }

        let stage = Stage(simulated: true)
        stage.heist = heist()
        check(play(ConstructionTroll(), stage), "chantier : se termine")
        check(visible().count == 1 && heist().isActive, "chantier : tout est dans le dossier")
        let folder = heist().folder!
        check((try? fm.contentsOfDirectory(atPath: folder.path)) == nil, "chantier : le dossier ne s'ouvre pas")
        check(rename(folder.path, folder.path + "x") != 0, "chantier : le dossier ne se déplace pas")
        check(play(ConstructionTroll(), stage) && visible().count == 1, "chantier : pas deux fois de suite")
        check(heist().restore().problems.isEmpty && snapshot() == before, "chantier : tout revient à l'identique")
        check(!heist().isActive, "chantier : plus de trace")

        // Coupure en plein déménagement.
        let cut = heist()
        try cut.begin(positions: [:])
        for item in try cut.items().prefix(5) { cut.take(item) }
        check(heist().restore().problems.isEmpty && snapshot() == before, "chantier : récupération après plantage")

        // Un fichier du même nom créé pendant le chantier.
        let clash = heist()
        try clash.begin(positions: [:])
        clash.take(desktop.appendingPathComponent("photo 1.png"))
        clash.lock()
        try write("photo 1.png", "nouveau")
        check(heist().restore().problems.isEmpty, "chantier : conflit de nom géré")
        func read(_ name: String) -> String? { try? String(contentsOf: desktop.appendingPathComponent(name), encoding: .utf8) }
        check(read("photo 1.png") == "nouveau" && read("photo 1 (rendu par le raton 1).png") == "1", "chantier : rien n'est écrasé")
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
