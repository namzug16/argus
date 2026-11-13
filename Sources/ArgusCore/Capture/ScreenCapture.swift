import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

public enum ScreenCapture {
    /// Capture the area of an app window, compositing every window of `pid` (so attached sheets and
    /// alerts appear) while excluding other apps. Bounds equal `frame`, keeping AX overlays aligned.
    public static func window(pid: pid_t, frame: Rect) async throws -> CapturedImage {
        try requirePermission()
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let appWindows = content.windows.filter { $0.owningApplication?.processID == pid }
        guard !appWindows.isEmpty else {
            throw ArgusError(.captureFailed, "No on-screen window of pid \(pid) is available to capture",
                             hint: "The window may be minimized or on another Space")
        }
        guard let display = content.displays.first(where: { $0.frame.contains(frame.center) }) ?? content.displays.first else {
            throw ArgusError(.captureFailed, "No display available to capture")
        }
        let area = frame.cgRect.intersection(display.frame)
        guard !area.isEmpty else { throw ArgusError(.captureFailed, "Window is off-screen") }
        let filter = SCContentFilter(display: display, including: appWindows)
        let local = area.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
        let image = try await capture(filter, size: area.size, sourceRect: local)
        return CapturedImage(image: image, bounds: Rect(area))
    }

    /// Capture a rectangle of the display that contains its center (main display by default).
    public static func region(_ rect: Rect?) async throws -> CapturedImage {
        try requirePermission()
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let probe = rect?.center ?? CGPoint(x: 1, y: 1)
        guard let display = content.displays.first(where: { $0.frame.contains(probe) }) ?? content.displays.first else {
            throw ArgusError(.captureFailed, "No display available to capture")
        }
        let area = rect?.cgRect.intersection(display.frame) ?? display.frame
        guard !area.isEmpty else { throw ArgusError(.captureFailed, "Requested region is off-screen") }
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let local = area.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
        let image = try await capture(filter, size: area.size, sourceRect: local)
        return CapturedImage(image: image, bounds: Rect(area))
    }

    private static func capture(_ filter: SCContentFilter, size: CGSize, sourceRect: CGRect?) async throws -> CGImage {
        let configuration = SCStreamConfiguration()
        let scale = CGFloat(filter.pointPixelScale)
        configuration.width = max(1, Int(size.width * scale))
        configuration.height = max(1, Int(size.height * scale))
        configuration.showsCursor = false
        if let sourceRect { configuration.sourceRect = sourceRect }
        do {
            return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        } catch {
            throw ArgusError(.captureFailed, "Screen capture failed: \(error.localizedDescription)",
                             hint: "If Screen Recording was just granted, restart the terminal. Run `argus doctor` to confirm the permission.")
        }
    }

    private static func requirePermission() throws {
        guard Permissions.screenRecordingGranted() else {
            throw ArgusError(.permissionDenied, "Screen Recording permission is not granted to this process",
                             hint: "System Settings → Privacy & Security → Screen & System Audio Recording: enable your terminal")
        }
    }
}
