import AppKit
import ApplicationServices
import Foundation

public enum Permissions {
    public static func accessibilityTrusted(prompt: Bool = false) -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    public static func screenRecordingGranted(request: Bool = false) -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        return request ? CGRequestScreenCaptureAccess() : false
    }

    public static func requireAccessibility() throws {
        guard accessibilityTrusted() else {
            throw ArgusError(
                .permissionDenied, "Accessibility permission is not granted to this process",
                hint: "Grant it to your terminal in System Settings → Privacy & Security → Accessibility, then rerun `argus doctor`")
        }
    }
}
