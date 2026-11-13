import SwiftUI

/// A harmless, expected interruption that tests dismiss through a recovery rule.
struct NoticeSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            Text("Notice")
                .font(.headline)
            Text("This notice is expected by the recovery tests.")
            Button("Dismiss Notice", action: dismissNotice)
                .accessibilityIdentifier("dismissNoticeButton")
        }
        .padding()
    }

    private func dismissNotice() {
        dismiss()
    }
}
