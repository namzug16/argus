import SwiftUI

/// Deterministic app for argus's own E2E suite: stable identifiers, a slow operation,
/// an unexpected alert, a known notice, focus loss, and self-moving windows.
@main
struct ArgusFixtureApp: App {
    @State private var model = FixtureModel()

    var body: some Scene {
        Window("Argus Fixture", id: "main") {
            ContentView()
                .environment(model)
        }
        .windowResizability(.contentSize)
        .commands {
            FixtureCommands(model: model)
        }
    }
}
