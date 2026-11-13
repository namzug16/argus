import SwiftUI

struct OperationSection: View {
    @Environment(FixtureModel.self) private var model

    var body: some View {
        HStack {
            Button("Start Slow Operation", action: startSlowOperation)
                .accessibilityIdentifier("slowButton")
            Button("Move Window", action: model.moveWindow)
                .accessibilityIdentifier("moveWindowButton")
            Spacer()
            Text(model.status)
                .accessibilityIdentifier("statusLabel")
        }
    }

    private func startSlowOperation() {
        Task { await model.startSlowOperation() }
    }
}
