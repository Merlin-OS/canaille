import Foundation

/// File hors de l'écran, revient les pattes pleines de boue et court partout.
@MainActor
final class MudTroll: Troll {
    private var muddy = false
    private var laps = 5
    private var target: CGPoint?
    private var travelled: CGFloat = 0
    private var left = false

    func update(_ stage: Stage, dt: Double) -> Bool {
        let raccoon = stage.raccoon
        guard muddy else {
            let exit = CGPoint(x: raccoon.position.x < stage.size.width / 2 ? -80 : stage.size.width + 80, y: raccoon.position.y)
            let goal = target ?? exit
            target = goal
            if raccoon.walk(to: goal, speed: Raccoon.runSpeed, dt: dt) { muddy = true; target = nil; stage.chatter() }
            return false
        }
        let goal = target ?? stage.randomPoint()
        target = goal
        let before = raccoon.position
        if raccoon.walk(to: goal, speed: Raccoon.runSpeed, dt: dt) { target = nil; laps -= 1 }
        travelled += hypot(raccoon.position.x - before.x, raccoon.position.y - before.y)
        if travelled > 26 {
            travelled = 0
            left.toggle()
            stage.addFootprint(at: CGPoint(x: raccoon.position.x, y: raccoon.position.y + (left ? 5 : -5)))
        }
        return laps == 0
    }
}
