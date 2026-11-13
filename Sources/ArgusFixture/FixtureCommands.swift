import SwiftUI

struct FixtureCommands: Commands {
    let model: FixtureModel

    var body: some Commands {
        CommandMenu("Fixture") {
            Button("Increment Counter", action: model.increment)
            Button("Reset Counter", action: model.resetCounter)
        }
    }
}
