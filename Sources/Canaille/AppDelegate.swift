import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var stage: Stage!
    private var current: Troll = Wander(duration: 10)
    private var isWandering = true
    private var paused = false
    private var item: NSStatusItem!
    private var timer: Timer?
    private var last = ProcessInfo.processInfo.systemUptime
    private let defaults = UserDefaults.standard

    private var canStealMouse: Bool {
        get { defaults.bool(forKey: "volDeSouris") }
        set { defaults.set(newValue, forKey: "volDeSouris") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        stage = Stage()
        stage.isMuted = defaults.bool(forKey: "muet")
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "🦝"
        // `--demo boue` : commence directement par cette bêtise.
        let arguments = CommandLine.arguments
        if let i = arguments.firstIndex(of: "--demo"), i + 1 < arguments.count,
           let entry = TrollCatalog.all.first(where: { $0.id == arguments[i + 1] }) {
            start(entry.make(), wandering: false)
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - last, 0.05)
        last = now
        guard !paused else { return }
        if current.update(stage, dt: dt) {
            start(isWandering ? TrollCatalog.random(allowMouse: canStealMouse) : Wander(), wandering: !isWandering)
        }
        stage.update(dt: dt)
    }

    private func start(_ troll: Troll, wandering: Bool) {
        current.finish(stage)
        current = troll
        isWandering = wandering
    }

    /// Relancer l'app alors qu'elle tourne : l'autre façon de la quitter, si l'icône est cachée.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Le raton est déjà là."
        alert.informativeText = "Tu peux aussi le gérer depuis l'icône 🦝 de la barre des menus."
        alert.addButton(withTitle: "Le laisser vivre")
        alert.addButton(withTitle: "Quitter Canaille")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn { NSApp.terminate(nil) }
        return false
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, on: Bool = false) {
            let i = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            i.target = self
            i.state = on ? .on : .off
        }
        for (index, entry) in TrollCatalog.all.enumerated() {
            add(entry.title, #selector(runTroll(_:)))
            menu.items.last?.tag = index
        }
        add("Pousser un cri", #selector(chatter))
        menu.addItem(.separator())
        add("Autoriser le vol de souris au hasard", #selector(toggleMouse), on: canStealMouse)
        add("Muet", #selector(toggleMute), on: stage.isMuted)
        add("Pause", #selector(togglePause), on: paused)
        add("Tout nettoyer", #selector(clean))
        add("Ouvrir le dossier des mots…", #selector(openNotes))
        menu.addItem(.separator())
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        menu.addItem(withTitle: "Canaille \(version)", action: nil, keyEquivalent: "")
        add("Quitter", #selector(quit))
    }

    @objc private func runTroll(_ sender: NSMenuItem) {
        paused = false
        start(TrollCatalog.all[sender.tag].make(), wandering: false)
    }
    @objc private func chatter() { stage.chatter() }
    @objc private func toggleMouse() { canStealMouse.toggle() }
    @objc private func toggleMute() { stage.isMuted.toggle(); defaults.set(stage.isMuted, forKey: "muet") }
    @objc private func togglePause() { paused.toggle() }
    @objc private func clean() { start(Wander(), wandering: true); stage.clean(); Parcels.closeAll() }
    @objc private func openNotes() {
        try? FileManager.default.createDirectory(at: Parcels.notesFolder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(Parcels.notesFolder)
    }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func screenChanged() { stage.screenChanged() }
}
