import AppKit
import Foundation
import IcecapCore

/// Queries of the window server, in global coordinates with a top-left origin.
enum WindowServer {
    /// The windows currently on screen.
    static func onScreenWindows() -> [WindowDescription] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return list.compactMap { entry in
            guard
                let processIdentifier = entry[kCGWindowOwnerPID as String] as? Int32,
                let layer = entry[kCGWindowLayer as String] as? Int,
                let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                let frame = CGRect(dictionaryRepresentation: bounds)
            else { return nil }
            return WindowDescription(processIdentifier: processIdentifier, layer: layer, frame: frame)
        }
    }

    /// The frames of every window at the status window level, on screen or not.
    static func statusWindowFrames() -> [CGRect] {
        guard let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        let statusLevel = Int(CGWindowLevelForKey(.statusWindow))
        return list.compactMap { entry in
            guard
                entry[kCGWindowLayer as String] as? Int == statusLevel,
                let bounds = entry[kCGWindowBounds as String] as? NSDictionary
            else { return nil }
            return CGRect(dictionaryRepresentation: bounds)
        }
    }

    /// `frame`, in AppKit's global coordinates with a bottom-left origin, in the window
    /// server's, with a top-left origin at the main display's top-left corner.
    static func globalFrame(_ frame: NSRect) -> CGRect {
        let mainDisplayHeight = CGDisplayBounds(CGMainDisplayID()).height
        return CGRect(x: frame.minX, y: mainDisplayHeight - frame.maxY, width: frame.width, height: frame.height)
    }

    /// The bounds of every active display.
    static func displayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return displays.prefix(Int(count)).map(CGDisplayBounds)
    }
}

extension NSScreen {
    /// The window server's identifier for this screen's display.
    var displayIdentifier: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? kCGNullDirectDisplay
    }
}
