import SwiftUI

struct ContentView: View {
    @Environment(FixtureModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 12) {
            NameSection()
            CounterSection()
            OperationSection()
            InterruptionSection()
            RowsList()
        }
        .padding()
        .frame(width: 420)
        .alert("Something went wrong", isPresented: $model.isShowingError) {
            Button("Close", role: .cancel) {}
        }
        .sheet(isPresented: $model.isShowingNotice) {
            NoticeSheet()
        }
    }
}
