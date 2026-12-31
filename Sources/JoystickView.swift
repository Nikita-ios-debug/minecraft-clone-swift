import UIKit

final class JoystickView: UIView {
    private(set) var vector = CGVector.zero

    var magnitude: CGFloat {
        return (vector.dx * vector.dx + vector.dy * vector.dy).squareRoot()
    }

    private var stickCenter = CGPoint.zero
    private var stickRadius: CGFloat = 24
    private var activeTouch: UITouch?

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        isUserInteractionEnabled = true
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        stickRadius = max(8, bounds.width * 0.16)
        if activeTouch == nil {
            stickCenter = CGPoint(x: bounds.midX, y: bounds.midY)
        }
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }

        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let baseRadius = min(bounds.width, bounds.height) / 2 - 4

        let colors = [
            UIColor(red: 40.0 / 255.0, green: 60.0 / 255.0, blue: 90.0 / 255.0, alpha: 60.0 / 255.0).cgColor,
            UIColor(red: 10.0 / 255.0, green: 20.0 / 255.0, blue: 40.0 / 255.0, alpha: 160.0 / 255.0).cgColor
        ] as CFArray
        let locations: [CGFloat] = [0, 1]
        let rect = CGRect(x: center.x - baseRadius, y: center.y - baseRadius, width: baseRadius * 2, height: baseRadius * 2)

        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
            ctx.saveGState()
            ctx.addEllipse(in: rect)
            ctx.clip()
            ctx.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: baseRadius,
                options: [.drawsAfterEndLocation]
            )
            ctx.restoreGState()
        }

        ctx.setStrokeColor(UIColor(red: 120.0 / 255.0, green: 200.0 / 255.0, blue: 255.0 / 255.0, alpha: 180.0 / 255.0).cgColor)
        ctx.setLineWidth(2)
        ctx.strokeEllipse(in: rect)

        let glowRadius = stickRadius * 1.5
        ctx.setFillColor(UIColor(red: 200.0 / 255.0, green: 240.0 / 255.0, blue: 255.0 / 255.0, alpha: 60.0 / 255.0).cgColor)
        ctx.fillEllipse(in: CGRect(
            x: stickCenter.x - glowRadius,
            y: stickCenter.y - glowRadius,
            width: glowRadius * 2,
            height: glowRadius * 2
        ))

        ctx.setFillColor(UIColor(red: 150.0 / 255.0, green: 220.0 / 255.0, blue: 255.0 / 255.0, alpha: 220.0 / 255.0).cgColor)
        ctx.fillEllipse(in: CGRect(
            x: stickCenter.x - stickRadius,
            y: stickCenter.y - stickRadius,
            width: stickRadius * 2,
            height: stickRadius * 2
        ))
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let loc = touch.location(in: self)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let d = ((loc.x - center.x) * (loc.x - center.x) + (loc.y - center.y) * (loc.y - center.y)).squareRoot()
        if d > min(bounds.width, bounds.height) / 2 {
            return
        }
        activeTouch = touch
        handle(touch)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        if activeTouch == nil {
            activeTouch = touch
        }
        if touch === activeTouch {
            handle(touch)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let active = activeTouch {
            if touches.contains(active) {
                reset()
            }
        } else {
            reset()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        reset()
    }

    private func handle(_ touch: UITouch) {
        let loc = touch.location(in: self)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = max(1, min(bounds.width, bounds.height) / 2 - stickRadius)
        var dx = loc.x - center.x
        var dy = loc.y - center.y
        let d = (dx * dx + dy * dy).squareRoot()
        if d > radius {
            dx = dx / d * radius
            dy = dy / d * radius
        }
        stickCenter = CGPoint(x: center.x + dx, y: center.y + dy)
        vector = CGVector(dx: dx / radius, dy: dy / radius)
        setNeedsDisplay()
    }

    private func reset() {
        activeTouch = nil
        stickCenter = CGPoint(x: bounds.midX, y: bounds.midY)
        vector = .zero
        setNeedsDisplay()
    }
}
