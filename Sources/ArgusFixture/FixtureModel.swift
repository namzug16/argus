import AppKit
import Observation

@Observable
final class FixtureModel {
    var name = ""
    var counter = 0
    var status = "Idle"
    var isShowingError = false
    var isShowingNotice = false

    /// Where Save writes; tests assert on it with fileExists.
    static let outputFile = URL.cachesDirectory.appending(path: "dev.namzug.argus.fixture/saved.txt")

    func increment() {
        counter += 1
    }

    func resetCounter() {
        counter = 0
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: Self.outputFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(name.utf8).write(to: Self.outputFile)
            status = "Saved"
        } catch {
            status = "Save failed: \(error.localizedDescription)"
        }
    }

    func startSlowOperation() async {
        status = "Working"
        try? await Task.sleep(for: .seconds(3))
        status = "Done"
    }

    func triggerError() {
        isShowingError = true
    }

    func showNoticeSoon() async {
        try? await Task.sleep(for: .milliseconds(500))
        isShowingNotice = true
    }

    /// Hands activation to Finder, simulating another app stealing focus.
    func yieldFocus() {
        let finder = "com.apple.finder"
        NSApp.yieldActivation(toApplicationWithBundleIdentifier: finder)
        NSRunningApplication.runningApplications(withBundleIdentifier: finder).first?.activate()
    }

    /// Moves the main window so tests prove selectors survive geometry changes.
    func moveWindow() {
        guard let window = NSApp.windows.first(where: { $0.isVisible }) else { return }
        var origin = window.frame.origin
        origin.x += origin.x > 400 ? -250 : 250
        origin.y += origin.y > 300 ? -120 : 120
        window.setFrameOrigin(origin)
        status = "Moved"
    }
}
