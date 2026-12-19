import AppKit

/// Ce dont le panneau a besoin de l'app. L'AppDelegate le fournit.
@MainActor
protocol PanelHost: AnyObject {
    var paused: Bool { get }
    var muted: Bool { get }
    var tapsOn: Bool { get }
    var hasSensor: Bool { get }
    var sensitivity: Int { get }
    var sensitivityTitles: [String] { get }
    var showIcon: Bool { get }
    var desktopActive: Bool { get }
    /// (id, titre) de chaque bêtise, dans l'ordre du menu.
    var trolls: [(id: String, title: String)] { get }
    var hotkeys: Hotkeys { get }

    /// `nil` si la bêtise n'a pas de réglage d'autorisation.
    func permission(_ id: String) -> Bool?
    func togglePause()
    func setMuted(_ on: Bool)
    func setTaps(_ on: Bool)
    func setSensitivity(_ index: Int)
    func setShowIcon(_ on: Bool)
    func setPermission(_ id: String, _ on: Bool)
    func run(id: String)
    func chatter()
    func giveBack()
    func cleanAll()
    func quit()
}

/// Le panneau secret : options et actions, ouvert par le raccourci clavier.
@MainActor
final class ControlPanel: NSObject, NSWindowDelegate {
    private weak var host: PanelHost?
    private var window: NSPanel?
    private var recording: Hotkeys.Action?
    private var monitor: Any?

    init(host: PanelHost) { self.host = host }

    func show() {
        if window == nil { build() }
        populate()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    func refresh() { if window?.isVisible == true { populate() } }

    private func build() {
        let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 380, height: 520),
                            styleMask: [.titled, .closable, .nonactivatingPanel, .utilityWindow],
                            backing: .buffered, defer: false)
        panel.title = "Canaille 🦝"
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        window = panel
    }

    func windowWillClose(_ notification: Notification) { stopRecording() }

    // MARK: Contenu

    private func populate() {
        guard let host, let window else { return }
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)

        // Grand bouton réveil / sommeil.
        let asleep = host.paused
        let toggle = button(asleep ? "▶︎  Réveiller le raton" : "⏸  Endormir le raton") { [weak self] in
            host.togglePause(); self?.populate()
        }
        toggle.bezelColor = asleep ? NSColor.systemGreen : NSColor.systemOrange
        stack.addArrangedSubview(toggle)
        toggle.widthAnchor.constraint(equalToConstant: 344).isActive = true

        stack.addArrangedSubview(header("Actions"))
        let actions = flow()
        for troll in host.trolls {
            actions.addArrangedSubview(button(troll.title, big: false) { [weak self] in
                host.run(id: troll.id); self?.window?.close()
            })
        }
        actions.addArrangedSubview(button("Pousser un cri", big: false) { host.chatter() })
        if host.desktopActive {
            actions.addArrangedSubview(button("Rendre le bureau", big: false) { [weak self] in
                host.giveBack(); self?.populate()
            })
        }
        actions.addArrangedSubview(button("Tout nettoyer", big: false) { [weak self] in
            host.cleanAll(); self?.populate()
        })
        stack.addArrangedSubview(actions)

        stack.addArrangedSubview(header("Réglages"))
        stack.addArrangedSubview(check("Autoriser le vol de souris au hasard",
                                        host.permission("souris") ?? false) { host.setPermission("souris", $0) })
        stack.addArrangedSubview(check("Autoriser le chantier du bureau au hasard",
                                        host.permission("chantier") ?? false) { [weak self] in
            host.setPermission("chantier", $0); self?.populate()
        })
        if host.hasSensor {
            stack.addArrangedSubview(check("Crier quand on tape le Mac", host.tapsOn) { host.setTaps($0) })
            let row = NSStackView()
            row.spacing = 8
            row.addArrangedSubview(NSTextField(labelWithString: "Sensibilité :"))
            let popup = NSPopUpButton()
            popup.addItems(withTitles: host.sensitivityTitles)
            popup.selectItem(at: host.sensitivity)
            popup.target = self
            popup.action = #selector(pickSensitivity(_:))
            row.addArrangedSubview(popup)
            stack.addArrangedSubview(row)
        }
        stack.addArrangedSubview(check("Muet", host.muted) { host.setMuted($0) })
        stack.addArrangedSubview(check("Afficher l'icône 🦝 dans la barre des menus", host.showIcon) { host.setShowIcon($0) })

        stack.addArrangedSubview(header("Raccourcis secrets"))
        for action in Hotkeys.Action.allCases { stack.addArrangedSubview(hotkeyRow(action)) }

        stack.addArrangedSubview(separator())
        let quit = button("Quitter Canaille (et tout rendre)", big: false) { host.quit() }
        quit.contentTintColor = .systemRed
        stack.addArrangedSubview(quit)
        let hint = NSTextField(wrappingLabelWithString:
            "L'app reste cachée. Pour la retrouver si tu oublies le raccourci, rouvre Canaille depuis le Finder.")
        hint.font = .systemFont(ofSize: 10)
        hint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(hint)
        hint.widthAnchor.constraint(equalToConstant: 344).isActive = true

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.documentView = stack
        stack.translatesAutoresizingMaskIntoConstraints = false
        window.contentView = scroll
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor),
        ])
    }

    private func hotkeyRow(_ action: Hotkeys.Action) -> NSView {
        let row = NSStackView()
        row.spacing = 6
        row.alignment = .centerY
        let name = NSTextField(labelWithString: action.title)
        name.font = .systemFont(ofSize: 11)
        row.addArrangedSubview(name)
        let combo = NSButton(title: recording == action ? "Tape une touche…" : host!.hotkeys.describe(for: action),
                             target: self, action: #selector(record(_:)))
        combo.bezelStyle = .roundRect
        combo.tag = Hotkeys.Action.allCases.firstIndex(of: action)!
        combo.keyEquivalent = ""
        row.addArrangedSubview(combo)
        if !host!.hotkeys.isDefault(action) {
            row.addArrangedSubview(button("↺", big: false) { [weak self] in
                self?.host?.hotkeys.reset(action); self?.populate()
            })
        }
        return row
    }

    // MARK: Enregistrement d'un raccourci

    @objc private func record(_ sender: NSButton) {
        let action = Hotkeys.Action.allCases[sender.tag]
        if recording == action { stopRecording(); populate(); return }
        recording = action
        host?.hotkeys.suspended = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.captured(event)
            return nil
        }
        populate()
    }

    private func captured(_ event: NSEvent) {
        guard let action = recording else { return }
        if event.keyCode == 53 { stopRecording(); populate(); return } // Échap annule
        let combo = Hotkeys.Combo(keyCode: UInt32(event.keyCode),
                                  modifiers: Hotkeys.carbonModifiers(event.modifierFlags))
        if host?.hotkeys.setCombo(action, combo) == true {
            stopRecording()
        } else {
            NSSound.beep() // sans Cmd/Ctrl, ou déjà pris
        }
        populate()
    }

    private func stopRecording() {
        recording = nil
        host?.hotkeys.suspended = false
        monitor.map { NSEvent.removeMonitor($0) }
        monitor = nil
    }

    @objc private func pickSensitivity(_ sender: NSPopUpButton) { host?.setSensitivity(sender.indexOfSelectedItem) }

    // MARK: Petits constructeurs

    private func header(_ text: String) -> NSView {
        let label = NSTextField(labelWithString: text.uppercased())
        label.font = .systemFont(ofSize: 10, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }

    private func separator() -> NSView {
        let line = NSBox()
        line.boxType = .separator
        line.widthAnchor.constraint(equalToConstant: 344).isActive = true
        return line
    }

    private func flow() -> NSStackView {
        // Une colonne de boutons d'action.
        let columns = NSStackView()
        columns.orientation = .vertical
        columns.alignment = .leading
        columns.spacing = 6
        return columns
    }

    private func button(_ title: String, big: Bool = true, _ action: @escaping () -> Void) -> NSButton {
        let button = CallbackButton(title: title, callback: action)
        button.bezelStyle = big ? .regularSquare : .rounded
        if big { button.controlSize = .large }
        button.font = .systemFont(ofSize: big ? 14 : 12)
        return button
    }

    private func check(_ title: String, _ on: Bool, _ action: @escaping (Bool) -> Void) -> NSButton {
        let button = CallbackButton(title: title, callback: {})
        button.setButtonType(.switch)
        button.state = on ? .on : .off
        button.font = .systemFont(ofSize: 12)
        button.onToggle = action
        return button
    }
}

/// Un bouton qui appelle une closure, sans sous-classer ni cibler l'AppDelegate.
private final class CallbackButton: NSButton {
    private let callback: () -> Void
    var onToggle: ((Bool) -> Void)?

    init(title: String, callback: @escaping () -> Void) {
        self.callback = callback
        super.init(frame: .zero)
        self.title = title
        target = self
        self.action = #selector(fire)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    @objc private func fire() {
        if let onToggle { onToggle(state == .on) } else { callback() }
    }
}

extension Hotkeys {
    func describe(for action: Action) -> String { Hotkeys.describe(combo(action)) }
}
