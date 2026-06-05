import AppKit

/// First responder for the whole HUD. Routes raw events through the
/// interaction state machine and drives the renderer.
final class OverlayView: NSView {
    private let renderer = HUDRenderer()
    private let captureService = CaptureService()
    private let imageOps = ImageOps()
    private var state: InteractionState = .crosshair
    private var gestureMonitor: Any?
    private var permissionPollTimer: Timer?
    /// Accumulated vertical cursor travel while the menu is open; every
    /// `menuRowTravel` points moves the highlighted row by one.
    private var menuScrollAccumulator: CGFloat = 0
    private let menuRowTravel: CGFloat = 28

    override init(frame: NSRect) {
        super.init(frame: frame)
        layer = renderer.rootLayer
        wantsLayer = true
        renderer.layout(bounds: bounds)
        // Start the reticle wherever the cursor already is.
        renderer.updateCrosshair(cursor: convertFromScreen(NSEvent.mouseLocation))
        installGestureMonitor()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit {
        if let gestureMonitor { NSEvent.removeMonitor(gestureMonitor) }
        permissionPollTimer?.invalidate()
    }

    override var acceptsFirstResponder: Bool { true }

    override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.activeAlways, .mouseMoved, .inVisibleRect],
            owner: self
        ))
        super.updateTrackingAreas()
    }

    private func convertFromScreen(_ screenPoint: NSPoint) -> CGPoint {
        guard let window else { return screenPoint }
        return convert(window.convertPoint(fromScreen: screenPoint), from: nil)
    }

    private func location(of event: NSEvent) -> CGPoint {
        convert(event.locationInWindow, from: nil)
    }

    // MARK: - Mouse

    override func mouseMoved(with event: NSEvent) {
        let p = location(of: event)
        switch state {
        case .crosshair:
            renderer.updateCrosshair(cursor: p)
        case .floating(let session):
            session.position = p
            renderer.updateFloating(session)
        case .pinned:
            renderer.updateCursorReticle(cursor: p)
        case .menu:
            // Vertical travel drives the menu highlight; down = next row.
            menuScrollAccumulator += event.deltaY
            let steps = Int(menuScrollAccumulator / menuRowTravel)
            if steps != 0 {
                menuScrollAccumulator -= CGFloat(steps) * menuRowTravel
                renderer.menu.moveSelection(by: steps)
            }
        default:
            break
        }
    }

    override func mouseDown(with event: NSEvent) {
        let p = location(of: event)
        switch state {
        case .crosshair:
            state = .dragging(anchor: p)
            renderer.updateSelection(rect: Geometry.rect(from: p, to: p))
        case .floating(let session):
            // Pin the image where it is; the cursor is free again.
            state = .pinned(session)
            renderer.setPinnedMode(true, cursor: p)
        case .pinned(let session):
            // Clicking the image re-grabs it onto the cursor.
            if session.contains(p) {
                state = .floating(session)
                renderer.setPinnedMode(false, cursor: p)
                session.position = p
                renderer.updateFloating(session)
            }
        case .menu(let session, let wasPinned):
            applyMenuAction(renderer.menu.selectedAction, to: session, wasPinned: wasPinned)
        default:
            break
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard case .dragging(let anchor) = state else { return }
        renderer.updateSelection(rect: Geometry.rect(from: anchor, to: location(of: event)))
    }

    override func mouseUp(with event: NSEvent) {
        guard case .dragging(let anchor) = state else { return }
        let rect = Geometry.rect(from: anchor, to: location(of: event))
        guard rect.width >= 4, rect.height >= 4 else {
            // Degenerate selection: treat as a cancelled drag.
            backToCrosshair(cursor: location(of: event))
            return
        }
        beginCapture(of: rect)
    }

    // MARK: - Capture

    private func beginCapture(of viewRect: CGRect) {
        state = .capturing
        renderer.hideSelection()
        renderer.showStatus("◢ ACQUIRING SECTOR ◣")
        guard let window, let screen = window.screen ?? NSScreen.main else { return }

        Task { @MainActor in
            do {
                let image = try await captureService.capture(
                    viewRect: viewRect, on: screen, excluding: window
                )
                let session = CaptureSession(
                    sourceRect: viewRect, image: image, pointSize: viewRect.size
                )
                session.position = self.convertFromScreen(NSEvent.mouseLocation)
                self.state = .floating(session)
                self.renderer.hideStatus()
                self.renderer.beginFloating(session)
                self.playEnhanceIntro(session)
            } catch CaptureError.permissionDenied {
                self.enterPermissionDeniedMode() // opens Settings via its fallback
            } catch {
                NSLog("ENHANCE capture failed: \(error)")
                self.renderer.showStatus("✕ ACQUISITION FAILED", danger: true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    self.renderer.hideStatus()
                    self.backToCrosshair(cursor: self.convertFromScreen(NSEvent.mouseLocation))
                }
            }
        }
    }

    /// Stand down: show the cursor, stop intercepting the pointer, and leave a
    /// banner up while we wait for the Screen Recording grant. Auto-relaunches
    /// the moment access appears (capture only works in a fresh process).
    func enterPermissionDeniedMode() {
        guard permissionPollTimer == nil else { return }
        state = .permissionDenied
        renderer.hideStatus()
        renderer.hideSelection()
        renderer.clearCapture()
        renderer.setCrosshairVisible(false)
        renderer.showStatus(
            "⚠ AWAITING SCREEN RECORDING ACCESS — GRANT IN SYSTEM SETTINGS · RESUMES AUTOMATICALLY ⚠",
            danger: true,
            atTop: true
        )
        NSCursor.unhide()
        (window as? OverlayWindow)?.enterPassiveMode()

        // Pops the system prompt — but only if no TCC entry exists yet.
        CGRequestScreenCaptureAccess()
        // If the prompt couldn't appear (stale entry from an older signature),
        // System Settings is the only path — open it for the user.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            if !CGPreflightScreenCaptureAccess() {
                Permissions.openScreenRecordingSettings()
            }
        }
        permissionPollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            DispatchQueue.main.async {
                guard CGPreflightScreenCaptureAccess() else { return }
                Self.relaunch()
            }
        }
    }

    /// Spawn a fresh instance (which will pass the pre-flight) and exit.
    private static func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-n", Bundle.main.bundlePath]
        try? process.run()
        NSApp.terminate(nil)
    }

    /// The obligatory "ENHANCE" beat: the capture lands heavily pixelated and
    /// resolves to full detail in three steps.
    private func playEnhanceIntro(_ session: CaptureSession) {
        guard
            let heavy = imageOps.pixelated(session.image, blocks: 8),
            let medium = imageOps.pixelated(session.image, blocks: 28)
        else { return }
        renderer.setFloatingContents(heavy)
        renderer.showStatus("▒ ENHANCING ▒")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
            self?.renderer.setFloatingContents(medium)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) { [weak self] in
            guard let self else { return }
            // session.image, not a captured copy — stays correct even if a
            // filter was somehow applied in the interim.
            self.renderer.setFloatingContents(session.image)
            self.renderer.hideStatus()
        }
    }

    // MARK: - Menu

    override func rightMouseDown(with event: NSEvent) {
        switch state {
        case .floating(let session):
            openMenu(session, wasPinned: false)
        case .pinned(let session):
            // Hide the roaming reticle while menu navigation owns the cursor.
            renderer.setPinnedMode(false, cursor: location(of: event))
            openMenu(session, wasPinned: true)
        case .menu(let session, let wasPinned):
            closeMenu(session, wasPinned: wasPinned)
        default:
            break
        }
    }

    private func openMenu(_ session: CaptureSession, wasPinned: Bool) {
        state = .menu(session, wasPinned: wasPinned)
        menuScrollAccumulator = 0
        renderer.showMenu(beside: session)
    }

    private func closeMenu(_ session: CaptureSession, wasPinned: Bool) {
        renderer.hideMenu()
        if wasPinned {
            state = .pinned(session)
            renderer.setPinnedMode(true, cursor: convertFromScreen(NSEvent.mouseLocation))
        } else {
            state = .floating(session)
        }
    }

    private func applyMenuAction(_ action: MenuAction, to session: CaptureSession, wasPinned: Bool) {
        switch imageOps.apply(action, to: session) {
        case .pixelsChanged:
            renderer.refreshFloatingContents(session)
        case .transformChanged:
            renderer.updateFloating(session)
        case .exported(let message):
            flashStatus(message)
        case .failed(let message):
            flashStatus(message, danger: true)
        }
        closeMenu(session, wasPinned: wasPinned)
    }

    private func flashStatus(_ message: String, danger: Bool = false) {
        renderer.showStatus(message, danger: danger)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
            self?.renderer.hideStatus()
        }
    }

    // MARK: - Gestures

    /// Pinch/rotate are routed through a local monitor (and swallowed) rather
    /// than responder overrides — delivery to borderless windows is flaky,
    /// the monitor sees every gesture event sent to this app regardless.
    private func installGestureMonitor() {
        gestureMonitor = NSEvent.addLocalMonitorForEvents(matching: [.magnify, .rotate]) { [weak self] event in
            guard let self else { return event }
            switch event.type {
            case .magnify: self.handleMagnify(event)
            case .rotate: self.handleRotate(event)
            default: break
            }
            return nil
        }
    }

    /// Gestures transform the capture whether it's on the cursor or pinned.
    private var gestureSession: CaptureSession? {
        switch state {
        case .floating(let session), .pinned(let session):
            return session
        default:
            return nil
        }
    }

    private func handleMagnify(_ event: NSEvent) {
        guard let session = gestureSession else { return }
        session.scale = min(8, max(0.05, session.scale * (1 + event.magnification)))
        renderer.updateFloating(session)
    }

    private func handleRotate(_ event: NSEvent) {
        guard let session = gestureSession else { return }
        session.rotation += CGFloat(event.rotation) * .pi / 180
        renderer.updateFloating(session)
    }

    // MARK: - Keyboard

    override func keyDown(with event: NSEvent) {
        let escKeyCode: UInt16 = 53
        guard event.keyCode == escKeyCode else { return }
        handleEscape()
    }

    /// Esc steps one state back; from the base state it quits.
    private func handleEscape() {
        switch state {
        case .crosshair, .permissionDenied:
            NSApp.terminate(nil)
        case .capturing:
            break
        case .menu(let session, let wasPinned):
            closeMenu(session, wasPinned: wasPinned)
        case .dragging, .floating, .pinned:
            backToCrosshair(cursor: convertFromScreen(NSEvent.mouseLocation))
        }
    }

    private func backToCrosshair(cursor: CGPoint) {
        state = .crosshair
        renderer.clearCapture()
        renderer.setPinnedMode(false, cursor: cursor)
        renderer.hideMenu()
        renderer.hideSelection()
        renderer.hideStatus()
        renderer.setCrosshairVisible(true)
        renderer.updateCrosshair(cursor: cursor)
    }
}
