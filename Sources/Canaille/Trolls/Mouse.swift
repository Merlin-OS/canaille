import Foundation

/// Attrape le curseur et s'enfuit avec, 3 secondes au plus. Un clic le libère.
@MainActor
final class MouseTroll: Troll {
    private var chase = 8.0
    private var hold = 3.0
    private var caught = false
    private var target: CGPoint?

    func update(_ stage: Stage, dt: Double) -> Bool {
        let raccoon = stage.raccoon
        guard caught else {
            chase -= dt
            let m = stage.mouse
            let side: CGFloat = m.x >= raccoon.position.x ? 1 : -1
            let spot = CGPoint(x: m.x - Raccoon.reach.x * side, y: m.y - Raccoon.reach.y)
            raccoon.walk(to: spot, speed: Raccoon.runSpeed * 1.3, dt: dt)
            if hypot(raccoon.grip.x - m.x, raccoon.grip.y - m.y) < 22 { caught = true; stage.chatter() }
            return chase <= 0
        }
        hold -= dt
        if hold <= 0 || stage.mousePressed { stage.chatter(); return true }
        let goal = target ?? stage.randomPoint()
        target = goal
        if raccoon.walk(to: goal, speed: Raccoon.runSpeed, dt: dt) { target = nil }
        stage.moveMouse(to: raccoon.grip)
        return false
    }
}
