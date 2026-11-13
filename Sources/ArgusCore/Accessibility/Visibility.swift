import ApplicationServices
import CoreGraphics
import Foundation

enum Visibility {
    /// Not hidden, window not minimized, and a non-empty frame on some display.
    /// Nil when the required attributes cannot be read.
    static func isVisible(_ node: AXNode) -> Bool? {
        if node.hidden == true { return false }
        if node.window?.minimized == true { return false }
        guard let frame = node.frame else { return nil }
        guard !frame.isEmpty else { return false }
        return displayBounds().contains { $0.intersects(frame.cgRect) }
    }

    /// Display rectangles in global top-left coordinates (the AX coordinate space).
    static func displayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return displays.map(CGDisplayBounds)
    }
}
