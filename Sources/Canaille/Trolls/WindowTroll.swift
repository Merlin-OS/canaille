import AppKit

/// Il attrape une (fausse) fenêtre et file la cacher hors de l'écran. Aucune vraie fenêtre n'est touchée.
@MainActor
final class WindowTroll: Troll {
    private enum Step { case approach, drag, gone }

    private var step = Step.approach
    private var window: NSPanel?
    private var spot = CGPoint.zero
    private var target: CGPoint?
    private var side: CGFloat = 1

    func update(_ stage: Stage, dt: Double) -> Bool {
        let raccoon = stage.raccoon
        switch step {
        case .approach:
            if window == nil {
                spot = CGPoint(x: stage.size.width * 0.5, y: stage.size.height * 0.55)
                let w = DecoyWindow.make(at: spot)
                if !stage.simulated { w.orderFrontRegardless() }
                window = w
            }
            let goal = CGPoint(x: spot.x - Raccoon.reach.x, y: spot.y - Raccoon.reach.y)
            if raccoon.walk(to: goal, speed: Raccoon.runSpeed, dt: dt) {
                side = raccoon.position.x < stage.size.width / 2 ? 1 : -1
                target = CGPoint(x: side < 0 ? -500 : stage.size.width + 500, y: spot.y)
                stage.chatter(.squeal)
                step = .drag
            }
        case .drag:
            let done = raccoon.walk(to: target!, speed: Raccoon.walkSpeed * 1.4, dt: dt, backwards: true)
            if let w = window {
                w.setFrameOrigin(CGPoint(x: raccoon.grip.x - w.frame.width / 2, y: raccoon.grip.y - w.frame.height / 2))
            }
            if done { window?.close(); window = nil; stage.chatter(.laugh); step = .gone }
        case .gone:
            return true
        }
        return false
    }

    func finish(_ stage: Stage) { window?.close() }
}

/// Une fenêtre leurre, au nom inquiétant, qui accepte d'aller hors de l'écran.
@MainActor
enum DecoyWindow {
    static let titles = [
        "Document sans titre", "Réunion_FINAL_v7.key", "budget.xlsx",
        "Sans titre 12", "ne_pas_supprimer", "thèse_chapitre_3.docx",
    ]

    static func make(at p: CGPoint) -> NSPanel {
        let size = CGSize(width: 360, height: 240)
        let panel = ParcelPanel(contentRect: CGRect(x: p.x - size.width / 2, y: p.y - size.height / 2,
                                                    width: size.width, height: size.height),
                                styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = titles.randomElement()!
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        let face = NSTextField(labelWithString: "🦝")
        face.font = .systemFont(ofSize: 90)
        face.alignment = .center
        face.frame = CGRect(x: 0, y: 60, width: size.width, height: 120)
        panel.contentView?.addSubview(face)
        return panel
    }
}
