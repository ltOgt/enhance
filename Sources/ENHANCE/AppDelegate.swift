import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var overlayWindow: OverlayWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let screen = NSScreen.main else {
            NSLog("ENHANCE: no screen available")
            NSApp.terminate(nil)
            return
        }
        let window = OverlayWindow(screen: screen)
        overlayWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // Pre-flight Screen Recording access BEFORE hiding the cursor and
        // capturing the pointer — otherwise the TCC dialog / System Settings
        // sit underneath an overlay the user can't click through.
        if CGPreflightScreenCaptureAccess() {
            NSCursor.hide()
        } else {
            (window.contentView as? OverlayView)?.enterPermissionDeniedMode()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSCursor.unhide()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
