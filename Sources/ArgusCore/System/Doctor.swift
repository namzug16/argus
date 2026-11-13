import AppKit
import ApplicationServices
import Foundation

public enum Doctor {
    public static func run(requestPermissions: Bool) -> DoctorResult {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let osOk = os.majorVersion >= 14
        let axOk = Permissions.accessibilityTrusted(prompt: requestPermissions)
        let screenOk = Permissions.screenRecordingGranted(request: requestPermissions)
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        let onConsole = session?[kCGSessionOnConsoleKey as String] as? Bool ?? false
        let checks = [
            DoctorCheck(name: "macosVersion", ok: osOk, required: true,
                        detail: "macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)",
                        hint: osOk ? nil : "argus requires macOS 14 or newer"),
            DoctorCheck(name: "accessibility", ok: axOk, required: true,
                        detail: axOk ? "granted" : "not granted",
                        hint: axOk ? nil : "System Settings → Privacy & Security → Accessibility: enable your terminal (or run `argus doctor --request-permissions`)"),
            DoctorCheck(name: "screenRecording", ok: screenOk, required: false,
                        detail: screenOk ? "granted" : "not granted (screenshots and failure images unavailable)",
                        hint: screenOk ? nil : "System Settings → Privacy & Security → Screen & System Audio Recording: enable your terminal"),
            DoctorCheck(name: "graphicalSession", ok: onConsole, required: true,
                        detail: onConsole ? "logged-in console session" : "no active console GUI session",
                        hint: onConsole ? nil : "Run argus from a logged-in, unlocked desktop session"),
        ]
        return DoctorResult(ok: checks.allSatisfy { $0.ok || !$0.required }, checks: checks)
    }
}
