import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Result of applying a menu action, so the caller knows what to refresh.
enum OpResult {
    case pixelsChanged          // session.image swapped → refresh layer contents
    case transformChanged       // flip factors changed → refresh layer transform
    case exported(message: String)
    case failed(message: String)
}

/// All one-shot image operations. Filters re-render pixels; flips stay
/// cheap layer-transform multiplies until export, where they get baked in.
final class ImageOps {
    private let context = CIContext()

    func apply(_ action: MenuAction, to session: CaptureSession) -> OpResult {
        switch action {
        case .flipHorizontal:
            session.flipX *= -1
            return .transformChanged
        case .flipVertical:
            session.flipY *= -1
            return .transformChanged
        case .sharpen:
            return filter(session) { input in
                let f = CIFilter.sharpenLuminance()
                f.inputImage = input
                f.sharpness = 0.9
                return f.outputImage
            }
        case .invert:
            return filter(session) { input in
                let f = CIFilter.colorInvert()
                f.inputImage = input
                return f.outputImage
            }
        case .grayscale:
            return filter(session) { input in
                let f = CIFilter.photoEffectMono()
                f.inputImage = input
                return f.outputImage
            }
        case .edges:
            return filter(session) { input in
                let f = CIFilter.edges()
                f.inputImage = input
                f.intensity = 4
                return f.outputImage
            }
        case .pixelate:
            return filter(session) { input in
                let f = CIFilter.pixellate()
                f.inputImage = input
                f.center = CGPoint(x: input.extent.midX, y: input.extent.midY)
                f.scale = Float(max(8, min(input.extent.width, input.extent.height) / 24))
                return f.outputImage
            }
        case .contrast:
            return filter(session) { input in
                let f = CIFilter.colorControls()
                f.inputImage = input
                f.contrast = 1.25
                f.saturation = 1.1
                return f.outputImage
            }
        case .copyToClipboard:
            let image = exportImage(session)
            let nsImage = NSImage(cgImage: image, size: session.pointSize)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.writeObjects([nsImage])
            return .exported(message: "✓ TRANSFERRED → CLIPBOARD")
        case .savePNG:
            return save(session)
        }
    }

    /// Pixelated copy at a given block count across the short edge — fuel for
    /// the capture-moment "enhance" resolve animation.
    func pixelated(_ image: CGImage, blocks: CGFloat) -> CGImage? {
        let input = CIImage(cgImage: image)
        let f = CIFilter.pixellate()
        f.inputImage = input
        f.center = CGPoint(x: input.extent.midX, y: input.extent.midY)
        f.scale = Float(max(2, min(input.extent.width, input.extent.height) / blocks))
        guard let output = f.outputImage?.cropped(to: input.extent) else { return nil }
        return context.createCGImage(output, from: input.extent)
    }

    /// Run a CIFilter over the session pixels, cropped back to the original
    /// extent (some filters, e.g. edges, change it).
    private func filter(_ session: CaptureSession, _ build: (CIImage) -> CIImage?) -> OpResult {
        let input = CIImage(cgImage: session.image)
        guard
            let output = build(input)?.cropped(to: input.extent),
            let cgImage = context.createCGImage(output, from: input.extent)
        else {
            return .failed(message: "✕ FILTER FAILED")
        }
        session.image = cgImage
        return .pixelsChanged
    }

    /// Current pixels with any flips baked in, for clipboard/disk export.
    private func exportImage(_ session: CaptureSession) -> CGImage {
        guard session.flipX < 0 || session.flipY < 0 else { return session.image }
        let input = CIImage(cgImage: session.image)
        let flipped = input
            .transformed(by: CGAffineTransform(scaleX: session.flipX, y: session.flipY))
            .transformed(by: CGAffineTransform(
                translationX: session.flipX < 0 ? input.extent.width : 0,
                y: session.flipY < 0 ? input.extent.height : 0
            ))
        return context.createCGImage(flipped, from: CGRect(origin: .zero, size: input.extent.size)) ?? session.image
    }

    private func save(_ session: CaptureSession) -> OpResult {
        let image = exportImage(session)
        let rep = NSBitmapImageRep(cgImage: image)
        rep.size = session.pointSize
        guard let data = rep.representation(using: .png, properties: [:]) else {
            return .failed(message: "✕ PNG ENCODE FAILED")
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let dir = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        let url = dir.appendingPathComponent("ENHANCE-\(formatter.string(from: Date())).png")
        do {
            try data.write(to: url)
            return .exported(message: "✓ WRITTEN → \(url.path)")
        } catch {
            return .failed(message: "✕ WRITE FAILED: \(error.localizedDescription)")
        }
    }
}
