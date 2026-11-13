import ArgusCore
import Foundation

struct ValidateResult: Encodable, TextRenderable {
    var schemaVersion = "1"
    var valid: Bool
    var files: [ValidatedFile]
    var diagnostics: [Diagnostic]

    var text: String {
        let lines = files.map { "\($0.valid ? "ok     " : "INVALID") \($0.file)" }
            + diagnostics.map { "  \($0.code) \($0.jsonPath): \($0.message)" }
        return lines.joined(separator: "\n")
    }
}
