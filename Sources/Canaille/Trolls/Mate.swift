import Foundation

/// Le raton part chercher sa compagne hors écran et revient à deux : câlin, balade en duo, et parfois une portée.
@MainActor
final class MateTroll: Troll {
    private enum Step { case leave, comeBack, nuzzle, together, part }

    private var step = Step.leave
    private var side: CGFloat = -1
    private var mate: Raccoon?
    private var target: CGPoint?
    private var meeting = CGPoint.zero
    private var clock = 0.0
    private var togetherFor = 0.0
    private var hadCub = false

    func update(_ stage: Stage, dt: Double) -> Bool {
        let raccoon = stage.raccoon
        clock += dt
        switch step {
        case .leave:
            if target == nil {
                side = raccoon.position.x < stage.size.width / 2 ? -1 : 1
                target = CGPoint(x: side < 0 ? -90 : stage.size.width + 90, y: raccoon.position.y)
            }
            if raccoon.walk(to: target!, speed: Raccoon.runSpeed, dt: dt) {
                mate = stage.spawnCompanion(from: side)
                meeting = CGPoint(x: stage.size.width * .random(in: 0.4...0.6),
                                  y: stage.size.height * .random(in: 0.3...0.55))
                target = nil
                clock = 0
                step = .comeBack
            }
        case .comeBack:
            let arrived = raccoon.walk(to: meeting, speed: Raccoon.walkSpeed * 1.6, dt: dt)
            mate?.walk(to: CGPoint(x: meeting.x - 60 * side, y: meeting.y), speed: Raccoon.walkSpeed * 1.6, dt: dt)
            if arrived { clock = 0; stage.chatter(.trill); step = .nuzzle }
        case .nuzzle:
            raccoon.facing = side < 0 ? 1 : -1
            mate?.facing = -raccoon.facing
            if Int(clock / 0.5) != Int((clock - dt) / 0.5) {
                raccoon.jump(); mate?.jump()
                if Bool.random() { stage.chatter(.squeal) }
            }
            if clock > 3 { clock = 0; togetherFor = .random(in: 14...24); step = .together }
        case .together:
            let goal = target ?? stage.randomPoint()
            target = goal
            if raccoon.walk(to: goal, speed: Raccoon.walkSpeed, dt: dt) {
                target = nil
                if Int.random(in: 0..<3) == 0 { stage.chatter() }
            }
            mate?.walk(to: CGPoint(x: raccoon.position.x - 55 * raccoon.facing, y: raccoon.position.y),
                       speed: Raccoon.walkSpeed * 1.3, dt: dt)
            if !hadCub, clock > togetherFor / 2, stage.cubs.count < 3 {
                hadCub = true
                let middle = ((mate?.position.x ?? raccoon.position.x) + raccoon.position.x) / 2
                stage.spawnCub(at: CGPoint(x: middle, y: raccoon.position.y))
                stage.chatter(.laugh)
            }
            if clock > togetherFor { step = .part }
        case .part:
            guard let mate else { return true }
            let exit = CGPoint(x: side < 0 ? -90 : stage.size.width + 90, y: mate.position.y)
            if mate.walk(to: exit, speed: Raccoon.runSpeed, dt: dt) {
                stage.dismissCompanion(mate)
                self.mate = nil
                return true
            }
        }
        return false
    }

    func finish(_ stage: Stage) {
        if let mate { stage.dismissCompanion(mate) }
    }
}
