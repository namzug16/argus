import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

public enum ScreenCapture {
    /// Capture one on-screen window of `pid`, matched to the AX window by frame (titles are not unique).
    public static func window(pid: pid_t, frame: Rect) async throws -> CapturedImage {
        try requirePermission()
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let candidates = content.windows.filter { $0.owningApplication?.processID == pid }
        guard let window = candidates.min(by: { distance($0.frame, frame.cgRect) < distance($1.frame, frame.cgRect) }) else {
            throw ArgusError(.captureFailed, "No on-screen window of pid \(pid) is available to capture",
                             hint: "The window may be minimized or on another Space")
        }
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let image = try await capture(filter, size: window.frame.size, sourceRect: nil)
        return CapturedImage(image: image, bounds: Rect(window.frame))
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
            throw ArgusError(.captureFailed, "Screen capture failed: \(error.localizedDescription)")
        }
    }

    private static func requirePermission() throws {
        guard Permissions.screenRecordingGranted() else {
            throw ArgusError(.permissionDenied, "Screen Recording permission is not granted to this process",
                             hint: "System Settings → Privacy & Security → Screen & System Audio Recording: enable your terminal")
        }
    }

    private static func distance(_ a: CGRect, _ b: CGRect) -> Double {
        abs(a.minX - b.minX) + abs(a.minY - b.minY) + abs(a.width - b.width) + abs(a.height - b.height)
    }
}
