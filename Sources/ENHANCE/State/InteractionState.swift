import AppKit

/// The interaction phases. Esc always steps one state back
/// (menu → floating → crosshair → quit).
enum InteractionState {
    /// Reticle tracks the cursor; mouse-down begins a selection.
    case crosshair
    /// Dragging out the selection rectangle.
    case dragging(anchor: CGPoint)
    /// Async screenshot in flight; input ignored.
    case capturing
    /// Captured image floats under the cursor, tethered to its source region.
    case floating(CaptureSession)
    /// Image pinned in place; the cursor roams free. Clicking the image re-grabs it.
    case pinned(CaptureSession)
    /// HUD action menu open beside the floating image.
    case menu(CaptureSession, wasPinned: Bool)
    /// Screen Recording TCC denied; show instructions.
    case permissionDenied
}

/// Mutable model for the single active capture.
final class CaptureSession {
    /// Where the screenshot was taken, in view space (bottom-left origin, points).
    let sourceRect: CGRect
    /// Current (possibly filtered) image pixels.
    var image: CGImage
    /// Display size in points (Retina-aware).
    let pointSize: CGSize
    /// Center of the floating image, in view space.
    var position: CGPoint
    /// Accumulated pinch scale.
    var scale: CGFloat = 1.0
    /// Accumulated rotation in radians (counterclockwise positive).
    var rotation: CGFloat = 0.0
    /// Flip factors; multiplied into the transform (-1 when flipped).
    var flipX: CGFloat = 1.0
    var flipY: CGFloat = 1.0

    init(sourceRect: CGRect, image: CGImage, pointSize: CGSize) {
        self.sourceRect = sourceRect
        self.image = image
        self.pointSize = pointSize
        self.position = CGPoint(x: sourceRect.midX, y: sourceRect.midY)
    }

    /// Full layer transform: flips, scale, then rotation about the center.
    var transform: CATransform3D {
        var t = CATransform3DMakeRotation(rotation, 0, 0, 1)
        t = CATransform3DScale(t, scale * flipX, scale * flipY, 1)
        return t
    }

    /// Hit-test a view-space point against the transformed floating image.
    func contains(_ point: CGPoint) -> Bool {
        // Undo the transform: translate to center, un-rotate, un-scale.
        let dx = point.x - position.x
        let dy = point.y - position.y
        let cosR = cos(-rotation)
        let sinR = sin(-rotation)
        let localX = (dx * cosR - dy * sinR) / (scale * flipX)
        let localY = (dx * sinR + dy * cosR) / (scale * flipY)
        return abs(localX) <= pointSize.width / 2 && abs(localY) <= pointSize.height / 2
    }

    /// The floating image's four corners in view space, after transform.
    var transformedCorners: [CGPoint] {
        let w = pointSize.width / 2
        let h = pointSize.height / 2
        let locals = [
            CGPoint(x: -w, y: -h), CGPoint(x: w, y: -h),
            CGPoint(x: w, y: h), CGPoint(x: -w, y: h),
        ]
        let cosR = cos(rotation)
        let sinR = sin(rotation)
        return locals.map { p in
            let x = p.x * scale * flipX
            let y = p.y * scale * flipY
            return CGPoint(
                x: position.x + x * cosR - y * sinR,
                y: position.y + x * sinR + y * cosR
            )
        }
    }
}
