import Foundation

/// Il s'installe, fait la sieste avec un petit « 💤 », et râle si la souris s'approche trop.
@MainActor
final class NapTroll: Troll {
    private var target: CGPoint?
    private var settled = false
    private var remaining = Double.random(in: 9...15)
    private var clock = 0.0

    func update(_ stage: Stage, dt: Double) -> Bool {
        let raccoon = stage.raccoon
        guard settled else {
            let goal = target ?? stage.randomPoint()
            target = goal
            if raccoon.walk(to: goal, speed: Raccoon.walkSpeed, dt: dt) { settled = true; stage.chatter(.grumble) }
            return false
        }
        clock += dt
        remaining -= dt
        stage.show("zzz", text: "💤", size: 30,
                   at: CGPoint(x: raccoon.position.x + 26 * raccoon.facing, y: raccoon.position.y + 92 + 6 * sin(clock * 3)))
        let mouse = stage.mouse
        if hypot(mouse.x - raccoon.position.x, mouse.y - raccoon.position.y) < 95 {
            raccoon.jump()
            remaining -= dt * 2
            if Int(clock * 2) != Int((clock - dt) * 2) { stage.chatter(.growl) }
        }
        return remaining <= 0
    }

    func finish(_ stage: Stage) { stage.hide("zzz") }
}
