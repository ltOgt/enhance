import AppKit
import ScreenCaptureKit

enum CaptureError: Error {
    case noDisplayMatch
    case permissionDenied
    case failed(Error)
}

/// One-shot region screenshots via ScreenCaptureKit, excluding the overlay
/// window so the HUD never appears in its own captures.
@MainActor
final class CaptureService {
    /// Capture `viewRect` (view space, bottom-left origin, points) from `screen`.
    /// Returns a Retina-resolution CGImage.
    func capture(viewRect: CGRect, on screen: NSScreen, excluding window: NSWindow) async throws -> CGImage {
        let content: SCShareableContent
        do {
            // First call triggers the Screen Recording TCC prompt.
            content = try await SCShareableContent.current
        } catch {
            throw CaptureError.permissionDenied
        }

        guard
            let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
            let display = content.displays.first(where: { $0.displayID == CGDirectDisplayID(screenNumber.uint32Value) })
        else {
            throw CaptureError.noDisplayMatch
        }

        let excludedWindows = content.windows.filter {
            $0.windowID == CGWindowID(window.windowNumber)
        }
        let filter = SCContentFilter(display: display, excludingWindows: excludedWindows)

        // SCK sourceRect is top-left origin, in points.
        let sourceRect = Geometry.flipToTopLeft(viewRect, totalHeight: screen.frame.height)
        let scale = screen.backingScaleFactor

        let config = SCStreamConfiguration()
        config.sourceRect = sourceRect
        config.width = max(1, Int(sourceRect.width * scale))
        config.height = max(1, Int(sourceRect.height * scale))
        config.showsCursor = false
        config.captureResolution = .best
        config.scalesToFit = false

        do {
            return try await SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: config
            )
        } catch {
            throw CaptureError.failed(error)
        }
    }
}
