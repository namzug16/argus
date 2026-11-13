import ApplicationServices
import ArgumentParser
import ArgusCore
import Foundation

struct ScreenshotCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "screenshot",
        abstract: "Capture an app window, an element, or the screen; optionally overlay numbered AX element bounds.",
        discussion: "--annotate also writes <out>.annotated.png and <out>.annotations.json mapping labels to elements.")

    @OptionGroup var output: OutputOptions
    @OptionGroup var target: AppTargetOptions
    @Option(help: "Inline selector JSON for an element to capture, e.g. '{\"role\":\"AXButton\",\"identifier\":\"save\"}'.")
    var selector: String?
    @Flag(help: "Capture the whole main display instead of a window.")
    var screen = false
    @Flag(help: "Overlay numbered rectangles for actionable elements.")
    var annotate = false
    @Option(help: "Output PNG path (default: artifacts/screenshot-<timestamp>.png).")
    var out: String?

    func run() async throws {
        let (target, selector, screen, annotate, out) = (target, selector, screen, annotate, out)
        try await execute(output) {
            let path = out ?? "artifacts/screenshot-\(Int(Date.now.timeIntervalSince1970)).png"
            let base = URL(filePath: path).standardizedFileURL.deletingPathExtension()
            var info: AppInfo?
            let subject: Evidence.Subject
            var pid: pid_t?
            if screen, target.app == nil, target.pid == nil {
                subject = .screen
            } else {
                let scope = try target.resolve()
                info = scope.info
                pid = scope.info.pid
                if screen {
                    subject = .screen
                } else if let selector {
                    let parsed = try SelectorParser.parse(selector)
                    guard let element = try SelectorEngine().resolveUnique(.inline(parsed), root: scope.window ?? scope.app) else {
                        let diagnosis = SelectorEngine().diagnoseMissing(.inline(parsed), root: scope.window ?? scope.app)
                        throw ArgusError(.elementNotFound, "No element matches --selector" + (diagnosis.message.map { " (\($0))" } ?? ""),
                                         selector: selector, nearMatches: diagnosis.nearMatches.isEmpty ? nil : diagnosis.nearMatches)
                    }
                    subject = .element(element)
                } else {
                    guard let window = scope.window ?? scope.app.node(kAXFocusedWindowAttribute)
                        ?? scope.app.node(kAXMainWindowAttribute) ?? scope.app.windows.first
                    else {
                        throw ArgusError(.elementNotFound, "The app has no window to capture",
                                         hint: "Open a window in the app first, or capture the display with --screen.")
                    }
                    subject = .window(window.topLevelWindow)
                }
            }
            let (files, annotations) = try await Evidence.capture(subject, pid: pid, base: base, annotate: annotate, tree: false)
            return (ScreenshotResult(app: info, files: files, annotations: annotate ? annotations : nil), .success)
        }
    }
}
