import AppKit

@MainActor
final class ApplicationDelegate: NSObject, NSApplicationDelegate {
    private var dividerController: DividerController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Asked before the Accessibility permission, so that the person grants it to the
        // copy that stays.
        if Installation.offerMoveIfNeeded() { return }
        // Two copies would share one divider position and push each other's icons; the
        // copy opened last takes over.
        guard Installation.endOtherCopies() else {
            NSApp.terminate(nil)
            return
        }
        if !AccessibilityClient.isTrusted {
            AccessibilityClient.requestTrust()
        }
        let controller = DividerController()
        dividerController = controller
        Task { await controller.start() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        dividerController?.reopen()
        return false
    }
}
