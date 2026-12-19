import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var stage: Stage!
    private var current: Troll = Wander(duration: 10)
    private var isWandering = true
    private var item: NSStatusItem?
    private var timer: Timer?
    private var last = ProcessInfo.processInfo.systemUptime
    private let defaults = UserDefaults.standard

    private let sensor = TapSensor()
    private var sensorWorks = false
    private var signals: [DispatchSourceSignal] = []

    let hotkeys = Hotkeys()
    private lazy var panel = ControlPanel(host: self)

    private static let sensitivities: [(title: String, threshold: Double)] = [
        ("Une pichenette suffit", 0.03), ("Normale", 0.06), ("Il faut taper franchement", 0.14),
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        stage = Stage()
        stage.isMuted = defaults.bool(forKey: "muet")
        stage.heist = Workspace.heist
        stage.iconPositions = Workspace.iconPositions
        // Un plantage pendant un chantier ? On rend tout avant de commencer.
        if Workspace.heist.isActive { giveBackDesktop() }
        listenToSignals()
        sensor.onTap = { [weak self] in self?.tapped(force: $0) }
        applySensitivity()
        sensorWorks = sensor.start()
        updateStatusItem()
        hotkeys.handler = { [weak self] in self?.hotkey($0) }
        hotkeys.start()

        // `--demo boue` : commence directement par cette bêtise.
        let arguments = CommandLine.arguments
        if let i = arguments.firstIndex(of: "--demo"), i + 1 < arguments.count,
           let entry = TrollCatalog.all.first(where: { $0.id == arguments[i + 1] }) {
            start(entry.make(), wandering: false)
        } else {
            start(EntranceTroll(), wandering: false) // au lancement, il déchire l'écran et surgit
        }

        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t

        // Première fois : on montre le panneau pour apprendre les raccourcis secrets.
        if !defaults.bool(forKey: "vuLePanneau") && !arguments.contains("--demo") {
            defaults.set(true, forKey: "vuLePanneau")
            panel.show()
        }
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - last, 0.05)
        last = now
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if current.update(stage, dt: dt) {
            start(isWandering ? TrollCatalog.random(isAllowed: defaults.bool(forKey:)) : Wander(), wandering: !isWandering)
        }
        stage.update(dt: dt)
    }

    private func start(_ troll: Troll, wandering: Bool) {
        current.finish(stage)
        current = troll
        isWandering = wandering
    }

    // MARK: Raccourcis secrets

    private func hotkey(_ action: Hotkeys.Action) {
        switch action {
        case .toggle: quit() // endort le raton : ferme l'app et remet le bureau en place
        case .panel: panel.show()
        }
    }

    // MARK: Icône de la barre des menus (cachée par défaut)

    private func updateStatusItem() {
        let wanted = defaults.bool(forKey: "afficherIcone")
        if wanted, item == nil {
            let created = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            created.button?.title = "🦝"
            let menu = NSMenu()
            menu.delegate = self
            created.menu = menu
            item = created
        } else if !wanted, let existing = item {
            NSStatusBar.system.removeStatusItem(existing)
            item = nil
        }
    }

    // MARK: Bureau

    func applicationWillTerminate(_ notification: Notification) {
        guard stage != nil else { return }
        current.finish(stage)
        _ = Workspace.giveBack()
    }

    /// `kill`, Ctrl-C ou l'installeur : on passe quand même par la sortie normale.
    private func listenToSignals() {
        for number in [SIGTERM, SIGINT, SIGHUP] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            signals.append(source)
        }
    }

    @objc private func giveBackDesktop() {
        start(Wander(), wandering: true)
        let problems = Workspace.giveBack().problems
        panel.refresh()
        guard !problems.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = "Le raton n'a pas réussi à tout rendre."
        alert.informativeText = problems.joined(separator: "\n") + "\n\nRien n'est perdu. Autorise Canaille à accéder au bureau, puis réessaie."
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func confirmDesktopHeist() -> Bool {
        if defaults.bool(forKey: "bureauExplique") { return true }
        let alert = NSAlert()
        alert.messageText = "Laisser le raton embarquer ton bureau ?"
        alert.informativeText = """
            Il range tout ce qui est sur ton bureau dans un dossier verrouillé. Enregistre d'abord les fichiers ouverts.

            Tout revient à sa place quand tu quittes l'app, ou avec « Rendre le bureau » dans le panneau. \
            macOS va te demander l'accès au bureau, puis au Finder pour replacer les icônes.
            """
        alert.addButton(withTitle: "Laisser faire")
        alert.addButton(withTitle: "Annuler")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        defaults.set(true, forKey: "bureauExplique")
        return true
    }

    private func confirmTyping() -> Bool {
        if defaults.bool(forKey: "clavierExplique") { return true }
        let alert = NSAlert()
        alert.messageText = "Laisser le raton taper au clavier ?"
        alert.informativeText = """
            Il tape de courtes bêtises dans la fenêtre active. Mets-toi sur une note vide : \
            évite les mots de passe et les documents importants. Un ⌘Z annule ce qu'il a tapé.
            """
        alert.addButton(withTitle: "Laisser faire")
        alert.addButton(withTitle: "Annuler")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        defaults.set(true, forKey: "clavierExplique")
        return true
    }

    // MARK: Tapes

    private var tapsEnabled: Bool { !defaults.bool(forKey: "ignoreLesTapes") }
    private var sensitivityIndex: Int { defaults.object(forKey: "sensibilite") as? Int ?? 1 }
    private func applySensitivity() {
        sensor.threshold = Self.sensitivities[min(max(sensitivityIndex, 0), Self.sensitivities.count - 1)].threshold
    }

    private func tapped(force: Double) {
        guard tapsEnabled else { return }
        stage.raccoon.jump()
        stage.chatter()
    }

    /// Rouvrir l'app depuis le Finder : le filet de secours si on oublie le raccourci.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel.show()
        return false
    }

    private func trigger(_ entry: TrollEntry) {
        if entry.id == TrollCatalog.desktopID && !confirmDesktopHeist() { return }
        if entry.id == TrollCatalog.typeID && !confirmTyping() { return }
        start(entry.make(), wandering: false)
    }

    // MARK: Menu (seulement si l'icône est affichée ; mêmes actions que le panneau)

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, on: Bool = false) {
            let i = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            i.target = self
            i.state = on ? .on : .off
        }
        add("Ouvrir le panneau…", #selector(openPanel))
        menu.addItem(.separator())
        for (index, entry) in TrollCatalog.all.enumerated() {
            add(entry.title, #selector(runTroll(_:)))
            menu.items.last?.tag = index
        }
        add("Pousser un cri", #selector(chatter))
        if Workspace.heist.isActive { add("Rendre le bureau", #selector(giveBackDesktop)) }
        add("Tout nettoyer", #selector(clean))
        add("Ouvrir le dossier des mots…", #selector(openNotes))
        menu.addItem(.separator())
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        menu.addItem(withTitle: "Canaille \(version)", action: nil, keyEquivalent: "")
        add("Quitter", #selector(quit))
    }

    @objc private func openPanel() { panel.show() }
    @objc private func runTroll(_ sender: NSMenuItem) { trigger(TrollCatalog.all[sender.tag]) }
    @objc func chatter() { stage.chatter() }
    @objc private func clean() { giveBackDesktop(); stage.clean(); Parcels.closeAll() }
    @objc private func openNotes() {
        try? FileManager.default.createDirectory(at: Parcels.notesFolder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(Parcels.notesFolder)
    }
    @objc func quit() { NSApp.terminate(nil) }
    @objc private func screenChanged() { stage.screenChanged() }
}

// MARK: - Ce que le panneau pilote

extension AppDelegate: PanelHost {
    var muted: Bool { stage.isMuted }
    var tapsOn: Bool { tapsEnabled }
    var hasSensor: Bool { sensorWorks }
    var sensitivity: Int { sensitivityIndex }
    var sensitivityTitles: [String] { Self.sensitivities.map(\.title) }
    var showIcon: Bool { defaults.bool(forKey: "afficherIcone") }
    var desktopActive: Bool { Workspace.heist.isActive }
    var trolls: [(id: String, title: String)] { TrollCatalog.all.map { ($0.id, $0.title) } }

    func permission(_ id: String) -> Bool? {
        TrollCatalog.all.first { $0.id == id }?.permission.map { defaults.bool(forKey: $0) }
    }

    func setMuted(_ on: Bool) { stage.isMuted = on; defaults.set(on, forKey: "muet") }
    func setTaps(_ on: Bool) { defaults.set(!on, forKey: "ignoreLesTapes") }
    func setSensitivity(_ index: Int) { defaults.set(index, forKey: "sensibilite"); applySensitivity() }
    func setShowIcon(_ on: Bool) { defaults.set(on, forKey: "afficherIcone"); updateStatusItem() }

    func setPermission(_ id: String, _ on: Bool) {
        guard let key = TrollCatalog.all.first(where: { $0.id == id })?.permission else { return }
        if on && id == TrollCatalog.desktopID && !confirmDesktopHeist() { return }
        if on && id == TrollCatalog.typeID && !confirmTyping() { return }
        defaults.set(on, forKey: key)
    }

    func run(id: String) { TrollCatalog.all.first { $0.id == id }.map(trigger) }
    func giveBack() { giveBackDesktop() }
    func cleanAll() { clean() }
}
