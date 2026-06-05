import Foundation

/// One-shot operations offered by the HUD menu, in display order.
enum MenuAction: CaseIterable {
    case sharpen
    case flipHorizontal
    case flipVertical
    case invert
    case grayscale
    case edges
    case pixelate
    case contrast
    case copyToClipboard
    case savePNG

    var label: String {
        switch self {
        case .sharpen: return "ENHANCE · SHARPEN"
        case .flipHorizontal: return "FLIP ⇋ HORIZONTAL"
        case .flipVertical: return "FLIP ⇵ VERTICAL"
        case .invert: return "INVERT POLARITY"
        case .grayscale: return "MONOCHROME"
        case .edges: return "EDGE TRACE"
        case .pixelate: return "PIXELATE"
        case .contrast: return "CONTRAST BOOST"
        case .copyToClipboard: return "COPY → CLIPBOARD"
        case .savePNG: return "WRITE → DISK"
        }
    }
}
