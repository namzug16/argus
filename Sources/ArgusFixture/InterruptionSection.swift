import SwiftUI

struct InterruptionSection: View {
    @Environment(FixtureModel.self) private var model

    var body: some View {
        HStack {
            Button("Trigger Error", action: model.triggerError)
                .accessibilityIdentifier("errorButton")
            Button("Show Notice Soon", action: showNoticeSoon)
                .accessibilityIdentifier("noticeButton")
            Button("Yield Focus", action: model.yieldFocus)
                .accessibilityIdentifier("yieldFocusButton")
        }
    }

    private func showNoticeSoon() {
        Task { await model.showNoticeSoon() }
    }
}
