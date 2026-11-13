import ArgumentParser
import ArgusCore
import Foundation

enum Output {
    static func json(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = (try? encoder.encode(value)) ?? Data(#"{"ok":false,"error":{"code":"INTERNAL_ERROR","message":"encoding failed"}}"#.utf8)
        return String(decoding: data, as: UTF8.self)
    }

    static func emit(_ value: some Encodable, format: OutputFormat) {
        if format == .text, let renderable = value as? any TextRenderable {
            print(renderable.text)
        } else {
            print(json(value))
        }
    }

    static func emitError(_ error: ArgusError, format: OutputFormat) {
        if format == .text {
            var line = "error \(error.code.rawValue): \(error.message)"
            if let path = error.jsonPath { line += " at \(path)" }
            if let hint = error.hint { line += "\nhint: \(hint)" }
            FileHandle.standardError.write(Data((line + "\n").utf8))
        } else {
            print(json(ErrorEnvelope(error: error)))
        }
    }
}
