import AppKit

/// Le raton (ou un bébé raton) : dessin en calques + déplacement.
@MainActor
final class Raccoon {
    static let walkSpeed: CGFloat = 90
    static let runSpeed: CGFloat = 330

    let layer = CALayer()
    /// Position des pattes, en coordonnées de l'écran.
    var position: CGPoint
    /// 1 = regarde à droite, -1 = regarde à gauche.
    var facing: CGFloat = 1
    let scale: CGFloat

    private let upper = CALayer()
    private let wing = CAShapeLayer()
    private let jaw = CAShapeLayer()
    private let arm = CAShapeLayer()
    private let legs = [CAShapeLayer(), CAShapeLayer()]
    private var stride: CGFloat = 0
    private var moved = false
    private var mouthOpenFor = 0.0
    private var hop: CGFloat = 0
    private var hopSpeed: CGFloat = 0

    /// Décalage de la main tendue par rapport aux pattes.
    static let reach = CGPoint(x: 31, y: 36)

    /// La main, en coordonnées de l'écran.
    var grip: CGPoint {
        CGPoint(x: position.x + Self.reach.x * scale * facing, y: position.y + Self.reach.y * scale)
    }

    init(position: CGPoint, scale: CGFloat = 1, baby: Bool = false) {
        self.position = position
        self.scale = scale
        build(baby: baby)
        render()
    }

    private func shape(_ path: CGPath, _ color: NSColor, into parent: CALayer) -> CAShapeLayer {
        let s = CAShapeLayer()
        s.path = path
        s.fillColor = color.cgColor
        s.contentsScale = 2
        parent.addSublayer(s)
        return s
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x, y: y, width: w, height: h), transform: nil)
    }

    private func line(_ points: [CGPoint], _ color: NSColor, width: CGFloat, into parent: CALayer) {
        let p = CGMutablePath()
        p.addLines(between: points)
        let s = shape(p, .clear, into: parent)
        s.strokeColor = color.cgColor
        s.lineWidth = width
        s.lineCap = .round
        s.lineJoin = .round
    }

    private func build(baby: Bool) {
        let fur = NSColor(srgbRed: 0.56, green: 0.57, blue: 0.62, alpha: 1)
        let shade = NSColor(srgbRed: 0.45, green: 0.46, blue: 0.51, alpha: 1)
        let light = NSColor(srgbRed: 0.93, green: 0.92, blue: 0.9, alpha: 1)
        let ink = NSColor(srgbRed: 0.14, green: 0.13, blue: 0.17, alpha: 1)
        let canvas = NSColor(srgbRed: 0.79, green: 0.62, blue: 0.4, alpha: 1)
        let rope = NSColor(srgbRed: 0.5, green: 0.34, blue: 0.18, alpha: 1)

        _ = shape(oval(-32, -5, 62, 10), NSColor(white: 0, alpha: 0.18), into: layer)

        for leg in legs {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 0, y: 17)); p.addLine(to: CGPoint(x: 0, y: 3)); p.addLine(to: CGPoint(x: 6, y: 3))
            leg.path = p
            leg.fillColor = nil
            leg.strokeColor = ink.cgColor
            leg.lineWidth = 8
            leg.lineCap = .round
            leg.lineJoin = .round
            leg.contentsScale = 2
            layer.addSublayer(leg)
        }

        layer.addSublayer(upper)
        // La queue rayée
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: -12, y: 19))
        tail.addCurve(to: CGPoint(x: -58, y: 30), control1: CGPoint(x: -30, y: 6), control2: CGPoint(x: -52, y: 8))
        let base = shape(tail, .clear, into: upper)
        base.strokeColor = fur.cgColor
        base.lineWidth = 15
        base.lineCap = .round
        let stripes = shape(tail, .clear, into: upper)
        stripes.strokeColor = ink.cgColor
        stripes.lineWidth = 15
        stripes.lineDashPattern = [6, 8]
        stripes.lineDashPhase = 6

        if !baby {
            // Le sac de butin, sur l'épaule
            _ = shape(oval(-50, 26, 38, 37), canvas, into: upper)
            line([CGPoint(x: -20, y: 56), CGPoint(x: -10, y: 60)], canvas, width: 9, into: upper)
            line([CGPoint(x: -19, y: 60), CGPoint(x: -15, y: 53)], rope, width: 3, into: upper)
            // Une pièce rapiécée
            _ = shape(CGPath(roundedRect: CGRect(x: -40, y: 36, width: 12, height: 11),
                             cornerWidth: 2, cornerHeight: 2, transform: nil), rope, into: upper)
        }
        _ = shape(oval(-20, 10, 40, 48), fur, into: upper)
        _ = shape(oval(-1, 14, 20, 36), light, into: upper)
        if !baby {
            line([CGPoint(x: -8, y: 42), CGPoint(x: -15, y: 55)], shade, width: 8, into: upper)
            _ = shape(oval(-20, 52, 10, 10), ink, into: upper)
        }
        // Le bras tendu, prêt à chiper : calque séparé, pivot à l'épaule, pour qu'il se balance à la course.
        let armPath = CGMutablePath()
        armPath.move(to: .zero)
        armPath.addLine(to: CGPoint(x: 19, y: -4))
        arm.path = armPath
        arm.strokeColor = shade.cgColor
        arm.fillColor = nil
        arm.lineWidth = 8
        arm.lineCap = .round
        arm.contentsScale = 2
        arm.position = CGPoint(x: 8, y: 40)
        let hand = CAShapeLayer()
        hand.path = CGPath(ellipseIn: CGRect(x: 15, y: -9, width: 11, height: 10), transform: nil)
        hand.fillColor = ink.cgColor
        hand.contentsScale = 2
        arm.addSublayer(hand)
        upper.addSublayer(arm)

        // Oreilles, tête, museau
        _ = shape(oval(-12, 79, 16, 18), shade, into: upper)
        _ = shape(oval(-8, 82, 8, 10), light, into: upper)
        _ = shape(oval(13, 80, 15, 17), shade, into: upper)
        _ = shape(oval(17, 83, 7, 9), light, into: upper)
        _ = shape(oval(-16, 50, 47, 39), fur, into: upper)
        jaw.path = oval(0, -9, 14, 11)
        jaw.fillColor = NSColor(srgbRed: 0.78, green: 0.3, blue: 0.33, alpha: 1).cgColor
        jaw.position = CGPoint(x: 18, y: 58)
        jaw.contentsScale = 2
        upper.addSublayer(jaw)
        _ = shape(oval(12, 52, 27, 18), light, into: upper)
        // Sourcils clairs puis masque de voleur
        _ = shape(oval(-3, 70, 33, 11), light, into: upper)
        _ = shape(CGPath(roundedRect: CGRect(x: -9, y: 62, width: 41, height: 14),
                         cornerWidth: 7, cornerHeight: 7, transform: nil), ink, into: upper)
        _ = shape(oval(1, 64.5, 9, 9), .white, into: upper)
        _ = shape(oval(5, 66.5, 5, 5), ink, into: upper)
        _ = shape(oval(19, 64.5, 9, 9), .white, into: upper)
        _ = shape(oval(23, 66.5, 5, 5), ink, into: upper)
        _ = shape(oval(33, 58, 8, 7), ink, into: upper)
    }

    func jump() { if hop == 0 { hopSpeed = 330 } }

    func chatter() { mouthOpenFor = 0.4 }

    /// Avance vers `target`. Renvoie `true` une fois arrivé.
    @discardableResult
    func walk(to target: CGPoint, speed: CGFloat, dt: Double, backwards: Bool = false) -> Bool {
        let dx = target.x - position.x, dy = target.y - position.y
        let distance = hypot(dx, dy)
        let step = speed * CGFloat(dt)
        if abs(dx) > 1 { facing = (dx > 0) != backwards ? 1 : -1 }
        guard distance > step else { position = target; return true }
        position.x += dx / distance * step
        position.y += dy / distance * step
        stride += step / (11 * scale)
        moved = true
        return false
    }

    func animate(dt: Double) {
        mouthOpenFor = max(0, mouthOpenFor - dt)
        hop = max(0, hop + hopSpeed * CGFloat(dt))
        hopSpeed = hop > 0 ? hopSpeed - 1300 * CGFloat(dt) : 0
        render()
        moved = false
    }

    private func render() {
        layer.position = position
        layer.transform = CATransform3DMakeScale(scale * facing, scale, 1)
        for (i, leg) in legs.enumerated() {
            let phase = stride + (i == 0 ? 0 : .pi)
            leg.position = CGPoint(x: (i == 0 ? -9 : 3) + (moved ? cos(phase) * 8 : 0),
                                   y: hop + (moved ? max(0, sin(phase)) * 7 : 0))
        }
        upper.position = CGPoint(x: 0, y: hop + (moved ? abs(sin(stride)) * 3 : 0))
        upper.transform = CATransform3DMakeRotation(moved ? sin(stride) * 0.05 : 0, 0, 0, 1)
        // Le bras se balance en opposition aux pattes quand il bouge.
        arm.transform = CATransform3DMakeRotation(moved ? sin(stride + .pi / 2) * 0.6 - 0.1 : -0.1, 0, 0, 1)
        let open = mouthOpenFor > 0 && Int(mouthOpenFor * 20) % 2 == 0
        jaw.transform = CATransform3DMakeTranslation(0, open ? -3 : 3, 0)
    }
}
