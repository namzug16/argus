import ArgusCore
import Foundation

struct ValidateResult: Encodable, TextRenderable {
    var schemaVersion = "1"
    var valid: Bool
    var files: [ValidatedFile]
    var diagnostics: [Diagnostic]

    var text: String {
        files.map { file in
            let problems = diagnostics.filter { $0.file == file.file }
                .map { "  \($0.code) \($0.jsonPath): \($0.message)" + ($0.hint.map { "\n    hint: \($0)" } ?? "") }
            return (["\(file.valid ? "ok     " : "INVALID") \(file.file)"] + problems).joined(separator: "\n")
        }.joined(separator: "\n")
    }
}
