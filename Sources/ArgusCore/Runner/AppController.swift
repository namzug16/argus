import AppKit
import ApplicationServices
import Foundation

/// The app under test, re-discovered on every access (pids change across relaunches).
final class AppController {
    let spec: AppSpec
    let bundleURL: URL?
    let bundleId: String?

    init(spec: AppSpec, test: LoadedTest) {
        self.spec = spec
        let pathURL = spec.path.map(test.resolve)
        bundleURL = pathURL ?? spec.bundleId.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
        bundleId = spec.bundleId ?? pathURL.flatMap { Bundle(url: $0)?.bundleIdentifier }
    }

    var label: String { bundleId ?? spec.path ?? "app" }
    var running: NSRunningApplication? { bundleId.flatMap(Apps.running) }
    var pid: pid_t? { running?.processIdentifier }
    var root: AXNode? { pid.map(AXNode.application) }
    var isFrontmost: Bool { pid.map(Apps.isFrontmost) ?? false }

    /// Running, finished launching, answering AX, and showing at least one window.
    var isReady: Bool {
        guard let running, running.isFinishedLaunching, let root = root else { return false }
        return root.raw(kAXRoleAttribute).error == .success && !root.windows.isEmpty
    }

    /// The focused top-level window (a focused sheet resolves to the window it is attached to).
    var focusedWindow: AXNode? {
        root.flatMap { $0.node(kAXFocusedWindowAttribute) ?? $0.node(kAXMainWindowAttribute) ?? $0.windows.first }?.topLevelWindow
    }

    func launch() async throws {
        guard let bundleURL, FileManager.default.fileExists(atPath: bundleURL.path) else {
            let location = bundleURL.map { " (looked at \($0.path))" } ?? ""
            throw ArgusError(.appNotFound, "Cannot locate the application bundle for \(label)\(location)",
                             hint: spec.path == nil
                                ? "No app with bundle id '\(label)' is installed. Install it, fix app.bundleId, or set app.path to the .app."
                                : "app.path resolves relative to the test file's directory; fix it or build the app first.")
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        do {
            _ = try await NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration)
        } catch {
            throw ArgusError(.appNotFound, "Launching \(bundleURL.path) failed: \(error.localizedDescription)",
                             hint: "Open it once by hand to clear any Gatekeeper or first-run prompt, and check the bundle is a valid, signed .app.")
        }
    }

    func activate() {
        guard let running else { return }
        running.activate()
        // Cooperative activation may refuse a background CLI; the AX route is honored more reliably.
        AXNode.application(running.processIdentifier).set(kAXFrontmostAttribute, kCFBooleanTrue)
    }

    func terminate(force: Bool) {
        guard let running else { return }
        if force { running.forceTerminate() } else { running.terminate() }
    }
}
