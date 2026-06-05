import AppKit
import QuartzCore

/// Owns the full HUD layer tree and all drawing. The OverlayView feeds it
/// state; it never handles events itself.
final class HUDRenderer {
    let rootLayer = CALayer()

    // Bottom → top.
    private let sourceGhost = CALayer()           // dimmed copy of the capture, left at its origin
    let crosshair = CrosshairLayer()              // reticle; also frames selection / source region
    private let tether = Theme.makeStrokeLayer(color: Theme.primaryDim, glow: false)
    private let selectionFill = CAShapeLayer()
    private let floatingImage = CALayer()
    private let floatingFrame = Theme.makeStrokeLayer(width: 2)
    private let cursorReticle = CrosshairLayer()
    private let scanline = CAGradientLayer()
    let menu = MenuLayer()
    private let readout = CATextLayer()       // live X/Y or W/H numbers by the reticle
    private let floatingInfo = CATextLayer()  // scale / angle under the floating image
    private let flashLayer = CALayer()        // capture moment flash
    private let statusText = CATextLayer()
    private let brandTag = CATextLayer()

    private(set) var bounds: CGRect = .zero

    init() {
        sourceGhost.opacity = 0.35
        sourceGhost.isHidden = true
        sourceGhost.contentsGravity = .resize

        selectionFill.fillColor = Theme.fill.cgColor
        selectionFill.strokeColor = nil
        selectionFill.isHidden = true

        tether.lineDashPattern = [4, 4]
        tether.isHidden = true

        floatingImage.isHidden = true
        floatingImage.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        floatingImage.contentsGravity = .resize
        floatingImage.minificationFilter = .trilinear
        Theme.applyGlow(to: floatingImage, radius: 14)

        floatingFrame.isHidden = true
        floatingFrame.anchorPoint = CGPoint(x: 0.5, y: 0.5)

        cursorReticle.showsBeams = false
        cursorReticle.boxSize = 36
        cursorReticle.isHidden = true

        Self.configureText(statusText, size: 22, color: Theme.primary)
        statusText.alignmentMode = .center
        Theme.applyGlow(to: statusText)

        Self.configureText(readout, size: 11, color: Theme.primary)
        Self.configureText(floatingInfo, size: 11, color: Theme.primaryDim)
        floatingInfo.alignmentMode = .center

        Self.configureText(brandTag, size: 11, color: Theme.primaryDim)
        brandTag.string = "ENHANCE ▸ TACTICAL CAPTURE v0.1 ▸ CHANNEL 04 SECURE"
        brandTag.isHidden = false
        Theme.applyPulse(to: brandTag, from: 0.35, to: 0.9, duration: 2.2)

        // Faint sweep bar drifting down the screen, because of course.
        scanline.colors = [
            NSColor.clear.cgColor,
            Theme.primary.withAlphaComponent(0.07).cgColor,
            NSColor.clear.cgColor,
        ]
        scanline.startPoint = CGPoint(x: 0.5, y: 0)
        scanline.endPoint = CGPoint(x: 0.5, y: 1)

        flashLayer.backgroundColor = NSColor(srgbRed: 0.75, green: 1.0, blue: 1.0, alpha: 1.0).cgColor
        flashLayer.opacity = 0

        for layer in [sourceGhost, crosshair, tether, selectionFill, floatingImage, floatingFrame,
                      cursorReticle, scanline, menu, readout, floatingInfo, flashLayer,
                      statusText, brandTag] as [CALayer] {
            rootLayer.addSublayer(layer)
        }
    }

    private static func configureText(_ layer: CATextLayer, size: CGFloat, color: NSColor) {
        layer.font = Theme.textFont as CFTypeRef
        layer.fontSize = size
        layer.foregroundColor = color.cgColor
        layer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        layer.isHidden = true
    }

    func layout(bounds: CGRect) {
        self.bounds = bounds
        withoutImplicitAnimation {
            rootLayer.frame = bounds
            crosshair.frame = bounds
            cursorReticle.frame = bounds
            statusText.frame = CGRect(
                x: 0, y: bounds.midY - 60, width: bounds.width, height: 32
            )
            brandTag.frame = CGRect(
                x: 18, y: bounds.maxY - 40, width: 500, height: 16
            )
            scanline.frame = CGRect(x: 0, y: bounds.maxY, width: bounds.width, height: 140)
        }
        startScanlineSweep()
    }

    private func startScanlineSweep() {
        let sweep = CABasicAnimation(keyPath: "position.y")
        sweep.fromValue = bounds.maxY + 70
        sweep.toValue = -70
        sweep.duration = 7
        sweep.repeatCount = .infinity
        scanline.add(sweep, forKey: "sweep")
    }

    // MARK: - Crosshair

    func updateCrosshair(cursor: CGPoint) {
        crosshair.update(cursor: cursor, in: bounds)
        setReadout(String(format: "X:%04d Y:%04d", Int(cursor.x), Int(cursor.y)), near: cursor)
    }

    func setCrosshairVisible(_ visible: Bool) {
        withoutImplicitAnimation {
            crosshair.isHidden = !visible
            if !visible { readout.isHidden = true }
        }
    }

    /// Telemetry text trailing the reticle, clamped on-screen.
    private func setReadout(_ text: String, near point: CGPoint) {
        withoutImplicitAnimation {
            readout.isHidden = false
            readout.string = text
            readout.frame = CGRect(
                x: min(point.x + 44, bounds.maxX - 130),
                y: max(point.y - 52, bounds.minY + 8),
                width: 130, height: 14
            )
        }
    }

    // MARK: - Selection

    func updateSelection(rect: CGRect) {
        withoutImplicitAnimation {
            selectionFill.isHidden = false
            selectionFill.path = CGPath(rect: rect, transform: nil)
        }
        crosshair.update(box: rect, in: bounds)
        setReadout(
            String(format: "W:%04d H:%04d", Int(rect.width), Int(rect.height)),
            near: CGPoint(x: rect.maxX, y: rect.minY)
        )
    }

    func hideSelection() {
        withoutImplicitAnimation { selectionFill.isHidden = true }
    }

    // MARK: - Floating capture

    /// Install the captured image: ghost stays at the source, the live copy
    /// floats under the cursor, tethered back home.
    func beginFloating(_ session: CaptureSession) {
        hideSelection()
        withoutImplicitAnimation {
            sourceGhost.isHidden = false
            sourceGhost.frame = session.sourceRect
            sourceGhost.contents = session.image

            floatingImage.isHidden = false
            floatingImage.bounds = CGRect(origin: .zero, size: session.pointSize)
            floatingImage.contents = session.image

            floatingFrame.isHidden = false
            floatingFrame.bounds = floatingImage.bounds
            floatingFrame.path = CrosshairLayer.bracketPath(
                box: floatingImage.bounds.insetBy(dx: -3, dy: -3),
                arm: min(18, min(session.pointSize.width, session.pointSize.height) / 3)
            )

            tether.isHidden = false
            readout.isHidden = true
            floatingInfo.isHidden = false
        }
        // Source region keeps the full crosshair framing.
        crosshair.update(box: session.sourceRect, in: bounds)
        updateFloating(session)
        flash(rect: session.sourceRect)
    }

    /// The capture moment: a quick photonic blink over the source region.
    private func flash(rect: CGRect) {
        withoutImplicitAnimation { flashLayer.frame = rect }
        let blink = CABasicAnimation(keyPath: "opacity")
        blink.fromValue = 0.8
        blink.toValue = 0.0
        blink.duration = 0.4
        blink.timingFunction = CAMediaTimingFunction(name: .easeOut)
        flashLayer.add(blink, forKey: "blink")
    }

    /// Reposition / re-transform the floating image and its tethers.
    func updateFloating(_ session: CaptureSession) {
        withoutImplicitAnimation {
            floatingImage.position = session.position
            floatingImage.transform = session.transform
            floatingFrame.position = session.position
            floatingFrame.transform = session.transform

            let path = CGMutablePath()
            let src = session.sourceRect
            let sourceCorners = [
                CGPoint(x: src.minX, y: src.minY), CGPoint(x: src.maxX, y: src.minY),
                CGPoint(x: src.maxX, y: src.maxY), CGPoint(x: src.minX, y: src.maxY),
            ]
            let corners = session.transformedCorners
            for (a, b) in zip(sourceCorners, corners) {
                path.move(to: a)
                path.addLine(to: b)
            }
            tether.path = path

            // Scale / rotation telemetry under the image.
            let lowestY = corners.map(\.y).min() ?? session.position.y
            floatingInfo.string = String(
                format: "×%.2f ∠%+04.0f°",
                session.scale,
                session.rotation * 180 / .pi
            )
            floatingInfo.frame = CGRect(
                x: session.position.x - 80,
                y: max(lowestY - 24, bounds.minY + 8),
                width: 160, height: 14
            )
        }
    }

    /// Swap pixels after a filter op.
    func refreshFloatingContents(_ session: CaptureSession) {
        setFloatingContents(session.image)
    }

    /// Directly set the floating layer's pixels (used by the enhance intro).
    func setFloatingContents(_ image: CGImage) {
        withoutImplicitAnimation {
            floatingImage.contents = image
        }
    }

    /// Drop the capture and return to plain reticle mode.
    func clearCapture() {
        withoutImplicitAnimation {
            sourceGhost.isHidden = true
            sourceGhost.contents = nil
            floatingImage.isHidden = true
            floatingImage.contents = nil
            floatingFrame.isHidden = true
            tether.isHidden = true
            floatingInfo.isHidden = true
        }
    }

    // MARK: - Pinned mode

    /// While pinned, the free-roaming cursor gets its own mini reticle.
    func setPinnedMode(_ pinned: Bool, cursor: CGPoint) {
        withoutImplicitAnimation { cursorReticle.isHidden = !pinned }
        if pinned { updateCursorReticle(cursor: cursor) }
    }

    func updateCursorReticle(cursor: CGPoint) {
        cursorReticle.update(cursor: cursor, in: bounds)
        setReadout(String(format: "X:%04d Y:%04d", Int(cursor.x), Int(cursor.y)), near: cursor)
    }

    // MARK: - Menu

    func showMenu(beside session: CaptureSession) {
        menu.show(beside: session, in: bounds)
    }

    func hideMenu() {
        menu.hide()
    }

    // MARK: - Status

    func showStatus(_ text: String, danger: Bool = false, atTop: Bool = false) {
        withoutImplicitAnimation {
            statusText.isHidden = false
            statusText.string = text
            statusText.foregroundColor = (danger ? Theme.danger : Theme.primary).cgColor
            // Top placement keeps the banner clear of System Settings during
            // the permission gate; default sits near screen center.
            statusText.frame = CGRect(
                x: 0,
                y: atTop ? bounds.maxY - 72 : bounds.midY - 60,
                width: bounds.width, height: 32
            )
        }
    }

    func hideStatus() {
        withoutImplicitAnimation { statusText.isHidden = true }
    }
}
