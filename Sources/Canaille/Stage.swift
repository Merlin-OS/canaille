import AppKit

/// La scène : une fenêtre transparente qui laisse passer les clics, et tout ce qui vit dessus.
@MainActor
final class Stage {
    let window: NSPanel
    private let root = CALayer()
    private let ground = CALayer()
    private(set) var size: CGSize
    let raccoon: Raccoon
    private(set) var cubs: [Cub] = []
    private(set) var bins: [TrashBin] = []
    private var prints: [Footprint] = []
    let simulated: Bool
    var isMuted = false
    /// `nil` : le raton n'a pas le droit de toucher au bureau.
    var heist: DesktopHeist?
    var iconPositions: () -> [String: [Int]] = { [:] }
    private var props: [String: CALayer] = [:]
    private(set) var companions: [Raccoon] = []
    /// Couleur des traces de pas ; `nil` = boue. Le peintre la fait varier.
    var trailColor: NSColor?
    private var tracks: [ObjectIdentifier: Track] = [:]
    private var tearLayer: CAShapeLayer?

    private struct Track { var last: CGPoint; var dist: CGFloat = 0; var left = false }

    struct Cub { let raccoon: Raccoon; var life: Double }
    struct TrashBin { let layer: CALayer; let position: CGPoint; var age = 0.0 }
    private struct Footprint { let layer: CALayer; var age = 0.0 }

    private static var screenSize: CGSize { NSScreen.screens.first?.frame.size ?? CGSize(width: 1280, height: 800) }

    /// `simulated` : aucun son, aucune fenêtre visible, la vraie souris n'est jamais touchée.
    init(simulated: Bool = false) {
        self.simulated = simulated
        size = Self.screenSize
        window = NSPanel(contentRect: CGRect(origin: .zero, size: size),
                         styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = .statusBar
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        let view = NSView(frame: CGRect(origin: .zero, size: size))
        view.layer = root
        view.wantsLayer = true
        window.contentView = view
        raccoon = Raccoon(position: CGPoint(x: -80, y: size.height * 0.3))
        root.addSublayer(ground)
        root.addSublayer(raccoon.layer)
        if !simulated { window.orderFrontRegardless() }
    }

    func setHidden(_ hidden: Bool) {
        guard !simulated else { return }
        if hidden { window.orderOut(nil) } else { window.orderFrontRegardless() }
    }

    func screenChanged() {
        size = Self.screenSize
        window.setFrame(CGRect(origin: .zero, size: size), display: true)
    }

    func randomPoint() -> CGPoint {
        CGPoint(x: .random(in: 80...max(81, size.width - 80)),
                y: .random(in: 60...max(61, size.height - 160)))
    }

    // MARK: Souris

    var mouse: CGPoint { simulated ? CGPoint(x: size.width / 2, y: size.height / 2) : NSEvent.mouseLocation }
    var mousePressed: Bool { !simulated && NSEvent.pressedMouseButtons != 0 }

    func moveMouse(to p: CGPoint) {
        guard !simulated else { return }
        let x = min(max(p.x, 1), size.width - 1), y = min(max(p.y, 1), size.height - 1)
        // CoreGraphics compte depuis le haut de l'écran principal.
        CGWarpMouseCursorPosition(CGPoint(x: x, y: size.height - y))
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    // MARK: Effets

    func chatter(_ cry: Chatter.Cry? = nil) {
        raccoon.chatter()
        if !simulated && !isMuted { Chatter.play(cry) }
    }

    // MARK: Accessoires

    func show(_ id: String, text: String? = nil, image: NSImage? = nil, size: CGFloat, at p: CGPoint, angle: CGFloat = 0) {
        let layer: CALayer
        if let existing = props[id] { layer = existing } else {
            if let text {
                let t = CATextLayer()
                t.string = text
                t.fontSize = size * 0.8
                t.alignmentMode = .center
                layer = t
            } else {
                layer = CALayer()
                layer.contents = image
            }
            layer.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            layer.contentsScale = 2
            root.addSublayer(layer)
            props[id] = layer
        }
        layer.position = p
        layer.transform = CATransform3DMakeRotation(angle, 0, 0, 1)
    }

    func move(_ id: String, to p: CGPoint) { props[id]?.position = p }

    func hide(_ id: String) { props.removeValue(forKey: id)?.removeFromSuperlayer() }

    func addFootprint(at p: CGPoint, facing: CGFloat = 1, color: NSColor? = nil) {
        let l = CAShapeLayer()
        let path = CGMutablePath()
        // Empreinte de patte : un coussinet et quatre doigts.
        path.addEllipse(in: CGRect(x: -5, y: -4, width: 9, height: 9))
        for angle in [-0.9, -0.3, 0.3, 0.9] as [CGFloat] {
            path.addEllipse(in: CGRect(x: cos(angle) * 10 * facing - 2, y: sin(angle) * 10 - 2, width: 4.5, height: 4.5))
        }
        l.path = path
        l.fillColor = (color ?? NSColor(srgbRed: 0.38, green: 0.24, blue: 0.12, alpha: 0.85)).cgColor
        l.position = p
        ground.addSublayer(l)
        prints.append(Footprint(layer: l))
    }

    /// Laisse des traces quand un raton court (pas quand il marche).
    private func trail(_ r: Raccoon, dt: Double) {
        let id = ObjectIdentifier(r)
        guard var t = tracks[id] else { tracks[id] = Track(last: r.position); return }
        let step = hypot(r.position.x - t.last.x, r.position.y - t.last.y)
        t.last = r.position
        if step / max(dt, 1e-4) > 165 {
            t.dist += step
            if t.dist >= 26 {
                t.dist = 0
                t.left.toggle()
                addFootprint(at: CGPoint(x: r.position.x, y: r.position.y + (t.left ? 5 : -5)), facing: r.facing, color: trailColor)
            }
        } else { t.dist = 0 }
        tracks[id] = t
    }

    // MARK: Compagne et bébés

    @discardableResult
    func spawnCompanion(from side: CGFloat) -> Raccoon {
        let r = Raccoon(position: CGPoint(x: side < 0 ? -90 : size.width + 90, y: raccoon.position.y))
        root.insertSublayer(r.layer, below: raccoon.layer)
        companions.append(r)
        return r
    }

    func dismissCompanion(_ r: Raccoon) {
        r.layer.removeFromSuperlayer()
        companions.removeAll { $0 === r }
        tracks[ObjectIdentifier(r)] = nil
    }

    func spawnCub(at p: CGPoint) {
        let baby = Raccoon(position: p, scale: 0.42, baby: true)
        root.insertSublayer(baby.layer, below: raccoon.layer)
        cubs.append(Cub(raccoon: baby, life: 75))
    }

    // MARK: Déchirure de l'écran (entrée au réveil)

    func tear(open: CGFloat, at p: CGPoint) {
        let width: CGFloat = 170, height = 150 * max(0, min(1, open))
        let layer: CAShapeLayer
        if let tearLayer { layer = tearLayer } else {
            let l = CAShapeLayer()
            l.contentsScale = 2
            root.insertSublayer(l, above: raccoon.layer) // au-dessus : le raton surgit du trou
            tearLayer = l
            layer = l
        }
        let n = 7
        var points: [CGPoint] = []
        for i in 0...n { // bord droit, de haut en bas
            let t = CGFloat(i) / CGFloat(n)
            points.append(CGPoint(x: sin(t * .pi) * (width / 2) + (i % 2 == 0 ? 7 : -7), y: height / 2 - t * height))
        }
        for i in 0...n { // bord gauche, de bas en haut
            let t = CGFloat(i) / CGFloat(n)
            points.append(CGPoint(x: -sin((1 - t) * .pi) * (width / 2) + (i % 2 == 0 ? -7 : 7), y: -height / 2 + t * height))
        }
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        layer.path = path
        layer.fillColor = NSColor.black.cgColor
        layer.strokeColor = NSColor.white.cgColor
        layer.lineWidth = 3
        layer.position = p
    }

    func closeTear() {
        tearLayer?.removeFromSuperlayer()
        tearLayer = nil
    }

    func dropBin() {
        let bin = CALayer()
        func part(_ path: CGPath, _ white: CGFloat) {
            let l = CAShapeLayer()
            l.path = path
            l.fillColor = NSColor(white: white, alpha: 1).cgColor
            bin.addSublayer(l)
        }
        part(CGPath(roundedRect: CGRect(x: -17, y: 0, width: 34, height: 42), cornerWidth: 4, cornerHeight: 4, transform: nil), 0.45)
        for x in [-10, -1.5, 7] as [CGFloat] { part(CGPath(rect: CGRect(x: x, y: 5, width: 3, height: 30), transform: nil), 0.35) }
        part(CGPath(roundedRect: CGRect(x: -21, y: 41, width: 42, height: 6), cornerWidth: 3, cornerHeight: 3, transform: nil), 0.3)
        part(CGPath(ellipseIn: CGRect(x: -5, y: 45, width: 10, height: 6), transform: nil), 0.3)
        bin.position = CGPoint(x: raccoon.position.x + 50 * raccoon.facing, y: raccoon.position.y)
        ground.addSublayer(bin)
        bins.append(TrashBin(layer: bin, position: bin.position))
    }

    func clean() {
        prints.forEach { $0.layer.removeFromSuperlayer() }
        bins.forEach { $0.layer.removeFromSuperlayer() }
        cubs.forEach { $0.raccoon.layer.removeFromSuperlayer() }
        companions.forEach { $0.layer.removeFromSuperlayer() }
        prints = []; bins = []; cubs = []; companions = []; tracks = [:]
        closeTear()
    }

    func update(dt: Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        for i in prints.indices {
            prints[i].age += dt
            if prints[i].age > 12 { prints[i].layer.opacity = Float(max(0, 1 - (prints[i].age - 12) / 3)) }
        }
        prints.removeAll { p in
            if p.age >= 15 { p.layer.removeFromSuperlayer() }
            return p.age >= 15
        }

        for i in bins.indices {
            bins[i].age += dt
            // Elle tremble, puis se renverse.
            let age = bins[i].age
            let wobble = age < 2.5 ? sin(age * 30) * 0.08 : min(1, (age - 2.5) / 0.3) * -.pi / 2
            bins[i].layer.transform = CATransform3DMakeRotation(wobble, 0, 0, 1)
        }
        for egg in bins where egg.age >= 5 {
            egg.layer.removeFromSuperlayer()
            let baby = Raccoon(position: egg.position, scale: 0.42, baby: true)
            root.insertSublayer(baby.layer, below: raccoon.layer)
            cubs.append(Cub(raccoon: baby, life: 75))
        }
        bins.removeAll { $0.age >= 5 }

        // Les bébés suivent en file indienne, puis s'en vont par le bord.
        var leader = raccoon
        for i in cubs.indices {
            cubs[i].life -= dt
            let baby = cubs[i].raccoon
            if cubs[i].life > 0 {
                let gap = hypot(leader.position.x - baby.position.x, leader.position.y - baby.position.y)
                if gap > 52 { baby.walk(to: leader.position, speed: min(360, 60 + gap), dt: dt) }
                leader = baby
            } else {
                baby.walk(to: CGPoint(x: -60, y: baby.position.y), speed: 160, dt: dt)
            }
            baby.animate(dt: dt)
        }
        cubs.removeAll { d in
            let gone = d.life <= 0 && d.raccoon.position.x <= -50
            if gone { d.raccoon.layer.removeFromSuperlayer() }
            return gone
        }
        trail(raccoon, dt: dt)
        for companion in companions { trail(companion, dt: dt); companion.animate(dt: dt) }
        raccoon.animate(dt: dt)
    }
}
