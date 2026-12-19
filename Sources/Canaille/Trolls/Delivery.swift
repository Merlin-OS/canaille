import AppKit

/// Va chercher une fenêtre hors de l'écran et la tire à bout de bras.
@MainActor
final class DeliveryTroll: Troll {
    enum Parcel { case note, update }
    private enum Step { case leaving, pulling }

    private let parcel: Parcel
    private var step = Step.leaving
    private var fromLeft = true
    private var target: CGPoint?
    private var window: NSWindow?

    init(_ parcel: Parcel) { self.parcel = parcel }

    func update(_ stage: Stage, dt: Double) -> Bool {
        let raccoon = stage.raccoon
        switch step {
        case .leaving:
            if target == nil {
                fromLeft = raccoon.position.x < stage.size.width / 2
                target = CGPoint(x: fromLeft ? -80 : stage.size.width + 80,
                                 y: min(max(raccoon.position.y, 120), stage.size.height - 320))
            }
            guard raccoon.walk(to: target!, speed: Raccoon.runSpeed * 0.8, dt: dt) else { return false }
            let w = parcel == .note ? Parcels.note(stage) : Parcels.update(stage)
            window = w
            if !stage.simulated { w.orderFrontRegardless() }
            let inside = w.frame.width + .random(in: 120...260)
            target = CGPoint(x: fromLeft ? inside : stage.size.width - inside, y: target!.y)
            step = .pulling
            return false
        case .pulling:
            // Il marche à reculons, la fenêtre au bout de la patte.
            let done = raccoon.walk(to: target!, speed: Raccoon.walkSpeed * 1.5, dt: dt, backwards: true)
            // Fenêtre fermée en route : il abandonne.
            if let w = window as? ParcelPanel, w.wasClosed { stage.chatter(); return true }
            if let w = window {
                w.setFrameOrigin(CGPoint(x: fromLeft ? raccoon.grip.x - w.frame.width : raccoon.grip.x,
                                         y: raccoon.grip.y - w.frame.height / 2))
            }
            if done { stage.chatter() }
            return done
        }
    }

    func finish(_ stage: Stage) {
        if stage.simulated { window?.close() }
    }
}

/// Panneau qui accepte de se trouver hors de l'écran.
final class ParcelPanel: NSPanel, NSWindowDelegate {
    private(set) var wasClosed = false
    var timer: Timer?

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    func windowWillClose(_ notification: Notification) {
        wasClosed = true
        timer?.invalidate()
        timer = nil
    }
}

@MainActor
enum Parcels {
    private static var open: [ParcelPanel] = []

    static let builtInNotes = [
        "j'étais jamais là.",
        "ceci est un braquage.\ndonne le goûter.",
        "j'ai lu tes mails.\nc'était long.",
        "ta poubelle est excellente\n5 étoiles",
        "j'ai appuyé sur un bouton\nje sais plus lequel",
        "IOU\n1 curseur\n(peut-être)",
        "to do :\n- poubelle\n- sieste\n- voler la souris",
    ]

    static var notesFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Canaille/Mots", isDirectory: true)
    }

    private static func randomNote() -> String {
        let files = (try? FileManager.default.contentsOfDirectory(at: notesFolder, includingPropertiesForKeys: nil)) ?? []
        let custom = files.filter { $0.pathExtension == "txt" }
            .compactMap { try? String(contentsOf: $0, encoding: .utf8) }
        return (builtInNotes + custom).randomElement()!
    }

    static func closeAll() {
        open.forEach { $0.close() }
        open = []
    }

    private static func panel(_ title: String, _ size: CGSize) -> ParcelPanel {
        open.removeAll { $0.wasClosed }
        // Jamais plus de 4 fenêtres à l'écran.
        while open.count >= 4 { open.removeFirst().close() }
        let p = ParcelPanel(contentRect: CGRect(origin: CGPoint(x: -2000, y: 0), size: size),
                            styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
        p.title = title
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.level = .floating
        p.delegate = p
        open.append(p)
        return p
    }

    static func note(_ stage: Stage) -> NSWindow {
        let p = panel("Mot du raton", CGSize(width: 270, height: 150))
        let label = NSTextField(wrappingLabelWithString: randomNote())
        label.font = NSFont(name: "Noteworthy-Bold", size: 18) ?? .systemFont(ofSize: 18)
        label.textColor = .black
        label.frame = CGRect(x: 16, y: 10, width: 238, height: 126)
        p.contentView!.addSubview(label)
        p.backgroundColor = NSColor(srgbRed: 1, green: 0.95, blue: 0.62, alpha: 1)
        return p
    }

    static func update(_ stage: Stage) -> NSWindow {
        let p = panel("Mise à jour du raton", CGSize(width: 320, height: 96))
        let label = NSTextField(labelWithString: "Installation des poubelles…")
        label.frame = CGRect(x: 20, y: 56, width: 280, height: 20)
        let bar = NSProgressIndicator(frame: CGRect(x: 20, y: 26, width: 280, height: 20))
        bar.isIndeterminate = false
        p.contentView!.addSubview(label)
        p.contentView!.addSubview(bar)
        guard !stage.simulated else { return p }
        let timer = Timer(timeInterval: 0.1, repeats: true) { _ in
            MainActor.assumeIsolated {
                if bar.doubleValue >= 99 {
                    bar.doubleValue = 3
                    label.stringValue = ["Oups, on recommence…", "Un raton a mangé le câble…",
                                         "Téléchargement du butin…"].randomElement()!
                } else {
                    bar.doubleValue += .random(in: 0...2.2)
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        p.timer = timer
        return p
    }
}
