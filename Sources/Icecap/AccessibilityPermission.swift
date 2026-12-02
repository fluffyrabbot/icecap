import Foundation
import OSLog

/// Whether icecap holds the Accessibility permission, checked every two seconds for as
/// long as icecap runs, so that both granting and withdrawing it take effect without a
/// restart. Without the permission no hidden icon could be listed or opened, so the group
/// is never hidden; see `GroupVisibility.isPermitted`.
@MainActor
final class AccessibilityPermission {
    static let log = Logger(subsystem: "com.memorysynchub.icecap", category: "permission")
    static let checkInterval: TimeInterval = 2

    private(set) var isGranted: Bool
    /// Called on the main actor whenever `isGranted` changes.
    var onChange: ((Bool) -> Void)?
    private var timer: Timer?
    private var isChecking = false

    init() {
        isGranted = AccessibilityClient.isTrusted
    }

    func startWatching() {
        guard timer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: Self.checkInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = 0.5
        self.timer = timer
    }

    private func check() {
        guard !isChecking else { return }
        isChecking = true
        Task {
            let granted = await AccessibilityClient.isPermissionEffective()
            isChecking = false
            guard granted != isGranted else { return }
            isGranted = granted
            if granted {
                Self.log.notice("the Accessibility permission was granted")
            } else {
                Self.log.error("the Accessibility permission was withdrawn; no icons are hidden until it is granted again")
            }
            onChange?(granted)
        }
    }
}
