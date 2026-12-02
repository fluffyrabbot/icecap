import CoreGraphics

/// The geometry of the divider and its spacer.
///
/// The divider is an ordinary narrow status item that shows a chevron. The spacer is an
/// invisible status item kept immediately left of the divider; while hiding, it becomes
/// wide enough to push every icon to its left beyond the display's left edge. Two items
/// are needed because macOS 26 draws nothing of a status item whose window extends past
/// the display, so a wide item cannot also show the chevron.
public enum Divider {
    /// The width of the spacer while it hides icons: wider than the menu bar of any
    /// display. macOS 26 clips a status item's window at about 5,000 points.
    public static let spacerHidingLength: CGFloat = 5_000

    /// The width of the spacer while the icons to its left are shown.
    public static let spacerShowingLength: CGFloat = 0

    /// How far, in points, an icon's right edge may extend past the divider's left edge
    /// while the icon still counts as left of the divider.
    public static let boundaryTolerance: CGFloat = 2

    /// The icons that belong to the group: those laid out on the divider's row whose
    /// right edge lies at or left of the divider's left edge, ordered left to right.
    /// Icons the system has parked, as those of applications turned off under Allow in the
    /// Menu Bar, lie on no row; see `isOnSameRow`.
    public static func groupItems(
        _ items: [MenuBarItem],
        dividerFrame: CGRect,
        excludingProcesses processIdentifiers: Set<Int32>
    ) -> [MenuBarItem] {
        items
            .filter { item in
                !processIdentifiers.contains(item.processIdentifier)
                    && item.isLaidOut
                    && isOnSameRow(item.frame, dividerFrame)
                    && item.frame.maxX <= dividerFrame.minX + boundaryTolerance
            }
            .sorted { $0.frame.minX < $1.frame.minX }
    }

    /// The amount by which the spacer's preferred position exceeds the divider's.
    /// Observed preferred positions are whole numbers, so no other icon can come between.
    public static let spacerPositionOffset: CGFloat = 0.5

    /// The preferred position that keeps the spacer immediately left of the divider.
    ///
    /// The system orders status items by their preferred positions, the smallest at the
    /// right, and records a new position whenever an item is dragged with ⌘.
    public static func spacerPreferredPosition(dividerPreferredPosition: CGFloat) -> CGFloat {
        dividerPreferredPosition + spacerPositionOffset
    }

    /// The preferred position to give the divider on first launch: immediately left of
    /// the leftmost icon that belongs to the system, so that every other application's
    /// icon starts in the group.
    ///
    /// Preferred positions order the icons and approximately equal the distance from an
    /// icon's right edge to the display's right edge, so the distance stands in for the
    /// system icon's own preferred position, which only its owner records.
    public static func initialPreferredPosition(
        items: [MenuBarItem],
        displayMaxX: CGFloat,
        fallback: CGFloat
    ) -> CGFloat {
        let systemItems = items.filter { item in
            item.isLaidOut && (item.bundleIdentifier?.hasPrefix("com.apple.") ?? false)
        }
        guard let leftmost = systemItems.min(by: { $0.frame.minX < $1.frame.minX }) else {
            return fallback
        }
        let distance = displayMaxX - leftmost.frame.minX
        guard distance > 1 else { return fallback }
        return distance - 1
    }

    /// The clearance, in points, that the shown group must keep from whatever bounds the
    /// status area on its left.
    public static let expansionClearance: CGFloat = 8

    /// The width of the group once shown: from its leftmost icon's left edge to its
    /// rightmost icon's right edge. The icons keep their spacing while pushed off the
    /// display, so the width is the same hidden or shown.
    public static func groupWidth(_ group: [MenuBarItem]) -> CGFloat {
        guard
            let minX = group.map(\.frame.minX).min(),
            let maxX = group.map(\.frame.maxX).max()
        else { return 0 }
        return maxX - minX
    }

    /// The right edge of whatever bounds the status area on the left of a display's menu
    /// bar: the front application's menu titles, the camera housing, or the display's
    /// own left edge, whichever lies furthest right.
    ///
    /// - Parameters:
    ///   - displayFrame: The display's bounds in global coordinates.
    ///   - menuTitleFrames: The frames of the front application's menu titles. Those not
    ///     on this display are ignored.
    ///   - unobscuredTopRightWidth: The width of the menu bar right of the camera housing,
    ///     on a display that has one.
    public static func statusAreaMinX(
        displayFrame: CGRect,
        menuTitleFrames: [CGRect],
        unobscuredTopRightWidth: CGFloat?
    ) -> CGFloat {
        var minX = displayFrame.minX
        if let unobscuredTopRightWidth {
            minX = max(minX, displayFrame.maxX - unobscuredTopRightWidth)
        }
        for frame in menuTitleFrames where frame.width > 0 && displayFrame.intersects(frame) {
            minX = max(minX, frame.maxX)
        }
        return minX
    }

    /// Whether a group of the given width, once shown, lies wholly between the status
    /// area's left bound and the divider. An empty group does not fit: there is nothing
    /// to show.
    ///
    /// Measure the width while the group is hidden. Shown on a display too narrow for it,
    /// the icons that do not fit are not laid out, and the group measures narrower than
    /// it is.
    public static func groupFits(width: CGFloat, dividerFrame: CGRect, statusAreaMinX: CGFloat) -> Bool {
        guard width > 0 else { return false }
        return dividerFrame.minX - width - expansionClearance >= statusAreaMinX
    }

    /// Where the icons of a group that should be hidden lie, relative to the display that
    /// holds the divider.
    public enum HiddenGroupPosition: Equatable, Sendable {
        /// Every icon lies off the divider's display, as once the spacer has widened and
        /// the menu bar has been laid out again.
        case offDisplay
        /// Some icons lie off the divider's display and others on it: the menu bar is still
        /// moving them, and the group measures far wider than it is.
        case straddling
        /// Every icon still lies on the divider's display: the spacer has pushed nothing.
        case onDisplay
        /// The divider lies on no display, so its display cannot be told.
        case unknown
    }

    /// Where the icons of a group that should be hidden lie. Only the divider's display
    /// counts: icons pushed off its left edge are not drawn on another display, though
    /// their frames may fall within one placed to its left.
    ///
    /// - Parameters:
    ///   - group: The group's icons, in global coordinates with a top-left origin.
    ///   - dividerFrame: The divider's frame, in the same coordinates.
    ///   - displays: The displays' bounds, in the same coordinates.
    public static func hiddenGroupPosition(
        _ group: [MenuBarItem],
        dividerFrame: CGRect,
        displays: [CGRect]
    ) -> HiddenGroupPosition {
        let center = CGPoint(x: dividerFrame.midX, y: dividerFrame.midY)
        guard let display = displays.first(where: { $0.contains(center) }) else { return .unknown }
        // Icons the system has not laid out, for want of room, lie nowhere; the rest decide.
        let laidOut = group.filter(\.isLaidOut)
        let onDisplayCount = laidOut.filter { display.intersects($0.frame) }.count
        if onDisplayCount == 0 { return .offDisplay }
        return onDisplayCount == laidOut.count ? .onDisplay : .straddling
    }

    /// How far, in points, an icon's vertical center may lie from the divider's while the
    /// icon still counts as on the divider's row.
    public static let rowTolerance: CGFloat = 1.5

    /// Whether an icon lies on the divider's row. The menu bar centers every icon
    /// vertically, whatever its height, so the icons of one row share a center. The system
    /// parks the icon of an application turned off under Allow in the Menu Bar in a window
    /// 22 points tall at the top of a display, whose center lies at least 4 points above
    /// that of a menu bar 30 or more points tall.
    static func isOnSameRow(_ frame: CGRect, _ dividerFrame: CGRect) -> Bool {
        abs(frame.midY - dividerFrame.midY) <= rowTolerance
    }

    /// Whether the window server holds a status window at `windowFrame`, the frame of a
    /// status item's own window in global coordinates with a top-left origin.
    ///
    /// On macOS 26 Control Center draws each status item in windows of its own, one per
    /// display, which the item's own window follows. While the item's application is
    /// turned off under Allow in the Menu Bar, Control Center draws nothing for it and the
    /// item's window is parked with a height that matches no status window, though the
    /// item still reports itself visible.
    public static func isDrawn(windowFrame: CGRect, statusWindowFrames: [CGRect]) -> Bool {
        statusWindowFrames.contains { frame in
            abs(frame.minX - windowFrame.minX) <= 1
                && abs(frame.minY - windowFrame.minY) <= 1
                && abs(frame.width - windowFrame.width) <= 1
                && abs(frame.height - windowFrame.height) <= 1
        }
    }
}
