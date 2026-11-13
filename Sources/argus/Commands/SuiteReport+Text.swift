import ArgusCore
import Foundation

extension SuiteReport: TextRenderable {
    var text: String {
        let summary = counts.sorted { $0.key < $1.key }.map { "\($0.value) \($0.key)" }.joined(separator: ", ")
        return (tests.map(\.text) + ["\(status.rawValue.uppercased()) suite \(suite): \(summary) (\(durationMs) ms)"])
            .joined(separator: "\n\n")
    }
}
