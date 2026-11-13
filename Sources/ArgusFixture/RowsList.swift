import SwiftUI

struct RowsList: View {
    private static let rows = Array(1...60)

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading) {
                ForEach(Self.rows, id: \.self) { row in
                    Text("Row \(row)")
                        .accessibilityIdentifier("row-\(row)")
                }
            }
        }
        .frame(height: 120)
        .accessibilityIdentifier("rowsList")
    }
}
