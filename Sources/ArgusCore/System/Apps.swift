import AppKit
import ApplicationServices
import Foundation

public enum Apps {
    public static func regularApps() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy != .prohibited && !$0.isTerminated }
    }

    public static func info(_ app: NSRunningApplication, probeAccessibility: Bool = false) -> AppInfo {
        AppInfo(
            name: app.localizedName,
            bundleId: app.bundleIdentifier,
            pid: app.processIdentifier,
            active: app.isActive,
            accessible: probeAccessibility ? AXNode.application(app.processIdentifier).raw(kAXRoleAttribute).error == .success : nil)
    }

    /// Resolve `--app` (bundle ID, else case-insensitive name) or `--pid` to exactly one running app.
    public static func find(query: String?, pid: Int32?) throws -> NSRunningApplication {
        if let pid {
            guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else {
                throw ArgusError(.appNotFound, "No running application with pid \(pid)")
            }
            return app
        }
        guard let query else { throw ArgusError(.invalidArguments, "Pass --app <name|bundleId> or --pid <pid>") }
        let apps = regularApps()
        var matches = apps.filter { $0.bundleIdentifier == query }
        if matches.isEmpty {
            matches = apps.filter { $0.localizedName?.caseInsensitiveCompare(query) == .orderedSame }
        }
        guard let first = matches.first else {
            throw ArgusError(.appNotFound, "No running application named or bundled as '\(query)'",
                             hint: "Run `argus apps` to list running applications")
        }
        guard matches.count == 1 else {
            throw ArgusError(.invalidArguments, "\(matches.count) running applications match '\(query)'",
                             hint: "Disambiguate with --pid: \(matches.map { String($0.processIdentifier) }.joined(separator: ", "))")
        }
        return first
    }

    public static func running(bundleId: String) -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first { !$0.isTerminated }
    }

    public static func isFrontmost(pid: pid_t) -> Bool {
        NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
    }
}
