import SwiftUI

struct NameSection: View {
    @Environment(FixtureModel.self) private var model

    var body: some View {
        @Bindable var model = model
        HStack {
            TextField("Name", text: $model.name)
                .accessibilityIdentifier("nameField")
            Button("Save", action: model.save)
                .accessibilityIdentifier("saveButton")
        }
    }
}
