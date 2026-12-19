import AppKit

/// Ouvre un chantier sur le bureau, construit un dossier, y range tout et le verrouille.
/// Tout est rendu quand on quitte l'app (voir `DesktopHeist`).
@MainActor
final class ConstructionTroll: Troll {
    private enum Step { case start, travel, build, fetch, carry, sweep, lock }

    private var step = Step.start
    private var site = CGPoint.zero
    private var clock = 0.0
    private var positions: [String: [Int]] = [:]
    private var items: [URL] = []
    private var trips = 6
    private var target: CGPoint?
    private var began = false

    func update(_ stage: Stage, dt: Double) -> Bool {
        guard let heist = stage.heist else { return true }
        let raccoon = stage.raccoon
        clock += dt
        switch step {
        case .start:
            guard !heist.isActive, let found = try? heist.items(), !found.isEmpty else { stage.chatter(.grumble); return true }
            positions = stage.iconPositions()
            items = found.shuffled()
            site = CGPoint(x: stage.size.width * .random(in: 0.35...0.6), y: stage.size.height * .random(in: 0.25...0.5))
            step = .travel
        case .travel:
            if raccoon.walk(to: site, speed: Raccoon.walkSpeed * 2, dt: dt) { step = .build; clock = 0 }
        case .build:
            let sign = CGPoint(x: site.x + 75, y: site.y + 25)
            stage.show("chantier", text: "🚧", size: 46, at: sign)
            let swing = abs(sin(clock * 9))
            stage.show("marteau", text: "🔨", size: 30, at: CGPoint(x: raccoon.grip.x + 8, y: raccoon.grip.y + 14 * swing),
                       angle: 0.9 * swing - 0.4)
            raccoon.facing = 1
            if Int(clock / 1.3) != Int((clock - dt) / 1.3) { stage.chatter(.grumble) }
            guard clock > 4.5 else { return false }
            stage.hide("marteau")
            do { try heist.begin(positions: positions) } catch { stage.chatter(.yelp); return true }
            began = true
            stage.chatter(.whistle)
            step = .fetch
        case .fetch:
            guard trips > 0, let item = items.last else { step = .sweep; return false }
            let goal = target ?? place(of: item, stage)
            target = goal
            guard raccoon.walk(to: goal, speed: Raccoon.runSpeed * 1.2, dt: dt) else { return false }
            items.removeLast()
            target = nil
            let icon = NSWorkspace.shared.icon(forFile: item.path)
            // Fichier verrouillé ou disparu : il le laisse.
            guard heist.take(item) else { return false }
            trips -= 1
            stage.show("butin", image: icon, size: 44, at: raccoon.grip)
            step = .carry
        case .carry:
            let home = raccoon.walk(to: site, speed: Raccoon.runSpeed, dt: dt)
            stage.move("butin", to: raccoon.grip)
            if home { stage.hide("butin"); step = .fetch }
        case .sweep:
            // Le reste y passe d'un coup.
            for _ in 0..<4 { if let item = items.popLast() { heist.take(item) } }
            guard items.isEmpty else { return false }
            raccoon.walk(to: site, speed: Raccoon.runSpeed, dt: dt)
            heist.lock()
            stage.chatter(.laugh)
            raccoon.jump()
            clock = 0
            step = .lock
        case .lock:
            stage.show("cadenas", text: "🔒", size: 44, at: CGPoint(x: raccoon.position.x, y: raccoon.position.y + 125 + 5 * sin(clock * 8)))
            return clock > 3
        }
        return false
    }

    /// Les pattes du raton sous l'icône, pour que sa main tombe dessus.
    private func place(of item: URL, _ stage: Stage) -> CGPoint {
        guard let p = positions[item.lastPathComponent.precomposedStringWithCanonicalMapping], p.count == 2 else { return stage.randomPoint() }
        let x = min(max(CGFloat(p[0]), 40), stage.size.width - 40)
        let y = min(max(stage.size.height - CGFloat(p[1]), 60), stage.size.height - 60)
        return CGPoint(x: x - Raccoon.reach.x, y: y - Raccoon.reach.y)
    }

    func finish(_ stage: Stage) {
        ["chantier", "marteau", "butin", "cadenas"].forEach(stage.hide)
        if began { stage.heist?.lock() }
    }
}
