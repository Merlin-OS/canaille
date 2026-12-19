import Foundation

/// Se balade innocemment entre deux bêtises.
@MainActor
final class Wander: Troll {
    private var remaining: Double
    private var target: CGPoint?
    private var pause = 0.0

    init(duration: Double = .random(in: 12...28)) { remaining = duration }

    func update(_ stage: Stage, dt: Double) -> Bool {
        remaining -= dt
        if pause > 0 { pause -= dt; return remaining <= 0 }
        let goal = target ?? stage.randomPoint()
        target = goal
        if stage.raccoon.walk(to: goal, speed: Raccoon.walkSpeed, dt: dt) {
            target = nil
            pause = .random(in: 0.6...2.5)
            if Int.random(in: 0..<4) == 0 { stage.chatter() }
        }
        return remaining <= 0
    }
}
