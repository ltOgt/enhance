import AppKit
import QuartzCore

/// The targeting reticle: a box outline around the cursor position with
/// beams extending from each side's midpoint out to the screen borders.
final class CrosshairLayer: CALayer {
    private let boxLayer = Theme.makeStrokeLayer()
    private let beamLayer = Theme.makeStrokeLayer(color: Theme.primaryDim, glow: false)
    private let bracketLayer = Theme.makeStrokeLayer(width: 2)

    var boxSize: CGFloat = 64

    /// Beams to the screen edges can be turned off (mini cursor reticle).
    var showsBeams: Bool = true {
        didSet { beamLayer.isHidden = !showsBeams }
    }

    override init() {
        super.init()
        addSublayer(beamLayer)
        addSublayer(boxLayer)
        addSublayer(bracketLayer)
        Theme.applyMarchingAnts(to: boxLayer)
        Theme.applyPulse(to: beamLayer, from: 0.5, to: 1.0)
    }

    override init(layer: Any) {
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Reposition the reticle around the cursor. View space.
    func update(cursor: CGPoint, in bounds: CGRect) {
        let box = CGRect(
            x: cursor.x - boxSize / 2,
            y: cursor.y - boxSize / 2,
            width: boxSize,
            height: boxSize
        )
        update(box: box, in: bounds)
    }

    /// Frame an arbitrary rect with the full crosshair treatment
    /// (used for the live selection and the persistent source region).
    func update(box: CGRect, in bounds: CGRect) {
        withoutImplicitAnimation {
            boxLayer.path = CGPath(rect: box, transform: nil)
            beamLayer.path = Self.beamPath(box: box, bounds: bounds)
            bracketLayer.path = Self.bracketPath(box: box.insetBy(dx: -5, dy: -5), arm: 9)
        }
    }

    /// Beams to the screen edges, leaving an updated path on every mouse move.
    private static func beamPath(box: CGRect, bounds: CGRect) -> CGPath {
        let m = Geometry.sideMidpoints(of: box)
        let path = CGMutablePath()
        path.move(to: m.left)
        path.addLine(to: CGPoint(x: bounds.minX, y: m.left.y))
        path.move(to: m.right)
        path.addLine(to: CGPoint(x: bounds.maxX, y: m.right.y))
        path.move(to: m.top)
        path.addLine(to: CGPoint(x: m.top.x, y: bounds.maxY))
        path.move(to: m.bottom)
        path.addLine(to: CGPoint(x: m.bottom.x, y: bounds.minY))
        return path
    }

    /// Sci-fi corner brackets: small L-shapes at each corner of a rect.
    static func bracketPath(box: CGRect, arm: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let corners: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: box.minX, y: box.minY), 1, 1),
            (CGPoint(x: box.maxX, y: box.minY), -1, 1),
            (CGPoint(x: box.minX, y: box.maxY), 1, -1),
            (CGPoint(x: box.maxX, y: box.maxY), -1, -1),
        ]
        for (corner, dx, dy) in corners {
            path.move(to: CGPoint(x: corner.x + arm * dx, y: corner.y))
            path.addLine(to: corner)
            path.addLine(to: CGPoint(x: corner.x, y: corner.y + arm * dy))
        }
        return path
    }
}
