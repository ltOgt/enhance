import AppKit

/// All coordinate-space conversions live here.
///
/// Spaces in play:
/// - View space: bottom-left origin, points (AppKit / our CALayers).
/// - Display space: top-left origin, points (ScreenCaptureKit sourceRect).
enum Geometry {
    /// Normalized rect spanned by two arbitrary corner points.
    static func rect(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(a.x - b.x),
            height: abs(a.y - b.y)
        )
    }

    /// Convert a bottom-left-origin view rect into a top-left-origin display
    /// rect (both in points) given the total height of the view/screen.
    static func flipToTopLeft(_ rect: CGRect, totalHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.minX,
            y: totalHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    /// Midpoints of each side of a rect: (left, right, top, bottom) in view space.
    static func sideMidpoints(of rect: CGRect) -> (left: CGPoint, right: CGPoint, top: CGPoint, bottom: CGPoint) {
        (
            left: CGPoint(x: rect.minX, y: rect.midY),
            right: CGPoint(x: rect.maxX, y: rect.midY),
            top: CGPoint(x: rect.midX, y: rect.maxY),
            bottom: CGPoint(x: rect.midX, y: rect.minY)
        )
    }
}
