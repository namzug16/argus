import SwiftUI

struct CounterSection: View {
    @Environment(FixtureModel.self) private var model

    var body: some View {
        HStack {
            Text("Count: \(model.counter)")
                .accessibilityIdentifier("counterLabel")
            Spacer()
            Button("Increment", action: model.increment)
                .accessibilityIdentifier("incrementButton")
        }
    }
}
