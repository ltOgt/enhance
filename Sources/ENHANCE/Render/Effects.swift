import AppKit
import QuartzCore

/// HUD visual language: cyan-on-black naval-procedural sci-fi.
enum Theme {
    static let primary = NSColor(srgbRed: 0.10, green: 0.92, blue: 1.00, alpha: 1.0)
    static let primaryDim = primary.withAlphaComponent(0.40)
    static let danger = NSColor(srgbRed: 1.00, green: 0.30, blue: 0.25, alpha: 1.0)
    static let fill = primary.withAlphaComponent(0.07)
    static let textFont = "Menlo"

    static let glowRadius: CGFloat = 6
    static let lineWidth: CGFloat = 1.0

    /// Cyan halo around a layer's content.
    static func applyGlow(to layer: CALayer, color: NSColor = Theme.primary, radius: CGFloat = Theme.glowRadius) {
        layer.shadowColor = color.cgColor
        layer.shadowRadius = radius
        layer.shadowOpacity = 0.9
        layer.shadowOffset = .zero
    }

    /// Animated marching-ants dashed stroke.
    static func applyMarchingAnts(to layer: CAShapeLayer, dash: [NSNumber] = [6, 4], duration: CFTimeInterval = 0.6) {
        layer.lineDashPattern = dash
        let anim = CABasicAnimation(keyPath: "lineDashPhase")
        anim.fromValue = 0
        anim.toValue = dash.reduce(0) { $0 + $1.doubleValue }
        anim.duration = duration
        anim.repeatCount = .infinity
        layer.add(anim, forKey: "marchingAnts")
    }

    /// Slow opacity pulse for idle HUD elements.
    static func applyPulse(to layer: CALayer, from: Float = 0.55, to: Float = 1.0, duration: CFTimeInterval = 1.4) {
        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = from
        anim.toValue = to
        anim.duration = duration
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "pulse")
    }

    /// Base config shared by all HUD stroke layers.
    static func makeStrokeLayer(color: NSColor = Theme.primary, width: CGFloat = Theme.lineWidth, glow: Bool = true) -> CAShapeLayer {
        let layer = CAShapeLayer()
        layer.strokeColor = color.cgColor
        layer.fillColor = nil
        layer.lineWidth = width
        if glow { applyGlow(to: layer, color: color) }
        return layer
    }
}

/// Run layout/property changes without implicit animations (zero-lag cursor tracking).
@inline(__always)
func withoutImplicitAnimation(_ body: () -> Void) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    body()
    CATransaction.commit()
}
