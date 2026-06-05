import AppKit

/// Full-screen transparent borderless window hosting the HUD.
/// `canBecomeKey` is load-bearing: pinch/rotate/keyDown events are only
/// delivered to a key window's responder chain.
final class OverlayWindow: NSWindow {
    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true

        let view = OverlayView(frame: NSRect(origin: .zero, size: screen.frame.size))
        contentView = view
        makeFirstResponder(view)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Permission-gate mode: let every pointer event pass through so System
    /// Settings and the TCC dialog stay clickable, but keep the banner visible
    /// above normal windows (.floating stays below system dialogs).
    func enterPassiveMode() {
        level = .floating
        ignoresMouseEvents = true
    }
}
