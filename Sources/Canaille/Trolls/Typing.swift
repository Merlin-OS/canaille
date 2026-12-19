import AppKit

/// Il rejoint le curseur et tape de courtes bêtises dans la fenêtre active.
/// Désactivé par défaut (réglage « clavier »), avec un avertissement avant la première fois.
@MainActor
final class TypeTroll: Troll {
    private static let phrases = ["coin coin ", "je suis un raton ", "rends le fromage ", "sdkfjghsdfkjg ", "honk honk "]
    private let text = Array(TypeTroll.phrases.randomElement()!)
    private var index = 0
    private var cooldown = 0.0
    private var target: CGPoint?
    private var near = false

    func update(_ stage: Stage, dt: Double) -> Bool {
        let raccoon = stage.raccoon
        guard near else {
            let mouse = stage.mouse
            let goal = CGPoint(x: mouse.x - 40 * (mouse.x >= raccoon.position.x ? 1 : -1), y: mouse.y - 50)
            target = goal
            if raccoon.walk(to: goal, speed: Raccoon.runSpeed, dt: dt) { near = true; stage.chatter(.squeal) }
            return false
        }
        cooldown -= dt
        if cooldown <= 0, index < text.count {
            Keyboard.type(String(text[index]), simulated: stage.simulated)
            raccoon.chatter()
            index += 1
            cooldown = 0.12
        }
        return index >= text.count
    }
}

/// Tape du texte dans la fenêtre active en postant des évènements clavier (sans autorisation spéciale).
@MainActor
enum Keyboard {
    static func type(_ string: String, simulated: Bool) {
        guard !simulated else { return }
        let source = CGEventSource(stateID: .combinedSessionState)
        var units = Array(string.utf16)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)
            event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: &units)
            event?.post(tap: .cghidEventTap)
        }
    }
}
