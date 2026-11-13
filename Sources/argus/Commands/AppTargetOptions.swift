import ApplicationServices
import ArgumentParser
import ArgusCore
import Foundation

struct AppTargetOptions: ParsableArguments {
    @Option(help: "Target app by bundle ID or name.")
    var app: String?

    @Option(help: "Target app by process ID.")
    var pid: Int32?

    @Option(help: "Limit to the window with this exact title (default: whole app, or focused window for screenshots).")
    var window: String?

    /// The running app, its AX element, and the requested window (if `--window` was given).
    @MainActor
    func resolve() throws -> (info: AppInfo, app: AXNode, window: AXNode?) {
        try Permissions.requireAccessibility()
        let running = try Apps.find(query: app, pid: pid)
        let appNode = AXNode.application(running.processIdentifier)
        guard appNode.raw(kAXRoleAttribute).error == .success else {
            throw ArgusError(.axUnavailable, "The app does not respond to Accessibility queries",
                             hint: "It may still be launching, be hung, or not expose AX")
        }
        var windowNode: AXNode?
        if let window {
            guard let match = appNode.windows.first(where: { $0.title == window }) else {
                let titles = appNode.windows.compactMap(\.title)
                throw ArgusError(.elementNotFound, "No window titled '\(window)'",
                                 hint: titles.isEmpty
                                     ? "The app exposes no titled windows; omit --window."
                                     : (Suggestions.closest(to: window, in: titles).map { "Did you mean '\($0)'? " } ?? "")
                                         + "Window titles must match exactly. Open windows: \(titles.map { "'\($0)'" }.joined(separator: ", ")).")
            }
            windowNode = match
        }
        return (Apps.info(running), appNode, windowNode)
    }
}
