import AppKit

/// Il court partout en laissant une traînée de pattes arc-en-ciel au lieu de boue.
@MainActor
final class PaintTroll: Troll {
    private var laps = 7
    private var target: CGPoint?
    private var hue = 0.0

    func update(_ stage: Stage, dt: Double) -> Bool {
        hue = (hue + dt * 0.5).truncatingRemainder(dividingBy: 1)
        stage.trailColor = NSColor(hue: hue, saturation: 0.85, brightness: 0.95, alpha: 0.85)
        let goal = target ?? stage.randomPoint()
        target = goal
        if stage.raccoon.walk(to: goal, speed: Raccoon.runSpeed, dt: dt) {
            target = nil
            laps -= 1
            if Bool.random() { stage.chatter(.trill) }
        }
        return laps == 0
    }

    func finish(_ stage: Stage) { stage.trailColor = nil }
}
