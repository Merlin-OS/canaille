import Foundation

/// L'entrée du raton : il déchire l'écran et surgit du trou. Jouée au lancement.
@MainActor
final class EntranceTroll: Troll {
    private enum Step { case rip, climb, close, done }

    private var step = Step.rip
    private var clock = 0.0
    private var spot: CGPoint?
    private var startY: CGFloat = 0

    func update(_ stage: Stage, dt: Double) -> Bool {
        clock += dt
        let spot = spot ?? {
            let p = CGPoint(x: stage.size.width * .random(in: 0.3...0.7), y: stage.size.height * .random(in: 0.35...0.6))
            self.spot = p
            startY = p.y - 85
            stage.raccoon.position = CGPoint(x: p.x, y: startY)
            stage.raccoon.facing = Bool.random() ? 1 : -1
            stage.chatter(.growl)
            return p
        }()
        switch step {
        case .rip:
            stage.tear(open: min(1, clock / 0.5), at: spot)
            if clock > 0.5 { clock = 0; step = .climb }
        case .climb:
            let p = min(1, clock / 0.6)
            stage.raccoon.position = CGPoint(x: spot.x, y: startY + (spot.y + 12 - startY) * p)
            stage.tear(open: 1, at: spot)
            if p >= 1 { clock = 0; stage.chatter(.yelp); step = .close }
        case .close:
            stage.tear(open: max(0, 1 - clock / 0.4), at: spot)
            if clock > 0.4 { stage.closeTear(); step = .done }
        case .done:
            return true
        }
        return false
    }

    func finish(_ stage: Stage) { stage.closeTear() }
}
