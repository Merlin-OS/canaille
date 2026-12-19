import Foundation

/// Renverse une poubelle, d'où sort un bébé raton qui le suit.
@MainActor
final class BinTroll: Troll {
    private var target: CGPoint?
    private var wait = 1.2

    func update(_ stage: Stage, dt: Double) -> Bool {
        guard stage.bins.count + stage.cubs.count < 5 else { return true }
        let goal = target ?? stage.randomPoint()
        target = goal
        guard stage.raccoon.walk(to: goal, speed: Raccoon.walkSpeed * 1.6, dt: dt) else { return false }
        wait -= dt
        guard wait <= 0 else { return false }
        stage.dropBin()
        stage.chatter()
        return true
    }
}
