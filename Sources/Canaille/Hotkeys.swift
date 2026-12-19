import AppKit
import Carbon.HIToolbox

/// Raccourcis clavier globaux, via l'API Carbon : ils marchent partout, l'app cachée,
/// et sans aucune autorisation macOS (ni Accessibilité, ni surveillance de saisie).
@MainActor
final class Hotkeys {
    enum Action: String, CaseIterable {
        case toggle, panel

        var title: String {
            switch self {
            case .toggle: return "Endormir le raton (ferme et range tout)"
            case .panel: return "Ouvrir le panneau Canaille"
            }
        }

        /// ⌃⌥⌘H endort le raton, ⌃⌥⌘G ouvre le panneau.
        var defaultCombo: Combo {
            switch self {
            case .toggle: return Combo(keyCode: UInt32(kVK_ANSI_H), modifiers: Combo.ctrlOptCmd)
            case .panel: return Combo(keyCode: UInt32(kVK_ANSI_G), modifiers: Combo.ctrlOptCmd)
            }
        }
    }

    struct Combo: Codable, Equatable {
        var keyCode: UInt32
        /// Masque de modificateurs Carbon (controlKey, optionKey, shiftKey, cmdKey).
        var modifiers: UInt32

        static let ctrlOptCmd = UInt32(controlKey | optionKey | cmdKey)

        /// Au moins Cmd ou Ctrl, sinon le raccourci volerait des touches ordinaires.
        var isValid: Bool { modifiers & UInt32(cmdKey | controlKey) != 0 }
    }

    var handler: ((Action) -> Void)?
    /// Suspendu pendant qu'on enregistre un nouveau raccourci.
    var suspended = false

    private var refs: [EventHotKeyRef?] = []
    private var actionsByID: [UInt32: Action] = [:]
    private var eventHandler: EventHandlerRef?

    private static let signature = OSType(0x43414E49) // 'CANI'

    func combo(_ action: Action) -> Combo {
        if let data = UserDefaults.standard.data(forKey: "raccourci.\(action.rawValue)"),
           let combo = try? JSONDecoder().decode(Combo.self, from: data), combo.isValid {
            return combo
        }
        return action.defaultCombo
    }

    func isDefault(_ action: Action) -> Bool { combo(action) == action.defaultCombo }

    /// Refuse un raccourci déjà pris par l'autre action.
    func setCombo(_ action: Action, _ combo: Combo) -> Bool {
        guard combo.isValid else { return false }
        for other in Action.allCases where other != action && self.combo(other) == combo { return false }
        UserDefaults.standard.set(try? JSONEncoder().encode(combo), forKey: "raccourci.\(action.rawValue)")
        register()
        return true
    }

    func reset(_ action: Action) {
        UserDefaults.standard.removeObject(forKey: "raccourci.\(action.rawValue)")
        register()
    }

    func start() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return noErr }
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let hotkeys = Unmanaged<Hotkeys>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { hotkeys.fire(id.id) }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
        register()
    }

    private func fire(_ id: UInt32) {
        guard !suspended, let action = actionsByID[id] else { return }
        handler?(action)
    }

    private func register() {
        for ref in refs { if let ref { UnregisterEventHotKey(ref) } }
        refs = []
        actionsByID = [:]
        for (index, action) in Action.allCases.enumerated() {
            let combo = self.combo(action)
            let id = UInt32(index + 1)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(combo.keyCode, combo.modifiers,
                                             EventHotKeyID(signature: Self.signature, id: id),
                                             GetApplicationEventTarget(), 0, &ref)
            if status == noErr {
                refs.append(ref)
                actionsByID[id] = action
            }
        }
    }

    // MARK: Affichage

    /// Rend un raccourci lisible, par exemple « ⌃⌥⌘H ».
    nonisolated static func describe(_ combo: Combo) -> String {
        var text = ""
        if combo.modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if combo.modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if combo.modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if combo.modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text + label(for: combo.keyCode)
    }

    /// Les modificateurs Carbon correspondant à un évènement clavier.
    nonisolated static func carbonModifiers(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        var mask: UInt32 = 0
        if flags.contains(.control) { mask |= UInt32(controlKey) }
        if flags.contains(.option) { mask |= UInt32(optionKey) }
        if flags.contains(.shift) { mask |= UInt32(shiftKey) }
        if flags.contains(.command) { mask |= UInt32(cmdKey) }
        return mask
    }

    private nonisolated static let labels: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 31: "O", 32: "U",
        34: "I", 35: "P", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        49: "␣", 36: "↩", 48: "⇥", 53: "⎋", 51: "⌫", 117: "⌦",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12",
        27: "-", 24: "=", 33: "[", 30: "]", 41: ";", 39: "'", 43: ",", 47: ".", 44: "/", 42: "\\", 50: "`",
    ]

    nonisolated static func label(for keyCode: UInt32) -> String {
        labels[keyCode] ?? "⌨\(keyCode)"
    }
}
