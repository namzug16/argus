import ArgusCore
import Foundation

/// Human rendering of an error's actionable parts for --format text.
enum ErrorText {
    static let compact: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    static func details(_ error: ArgusError, indent: String) -> String {
        var lines: [String] = []
        if let expected = error.expected { lines.append("expected: \(expected)") }
        if let actual = error.actual { lines.append("actual:   \(actual)") }
        for candidate in error.candidates ?? [] {
            var line = "candidate: \(label(candidate))"
            if let selector = candidate.selectorCandidates?.first?.selector, let json = try? compact.encode(selector) {
                line += " → use \(String(decoding: json, as: UTF8.self))"
            }
            lines.append(line)
        }
        for match in error.nearMatches ?? [] {
            let element = match.element
            let differences = match.differences.sorted { $0.key < $1.key }.map { "\($0.key)=\"\($0.value)\"" }.joined(separator: ", ")
            var line = "near match: \(label(element)) differs in \(differences)"
            if let selector = element.selectorCandidates?.first?.selector, let json = try? compact.encode(selector) {
                line += " → use \(String(decoding: json, as: UTF8.self))"
            }
            lines.append(line)
        }
        if let hint = error.hint { lines.append("hint: \(hint)") }
        return lines.map { "\n\(indent)\($0)" }.joined()
    }

    private static func label(_ element: ElementInfo) -> String {
        let name = element.identifier ?? element.title ?? element.description ?? element.value ?? "unnamed"
        return "\(element.role ?? "?") '\(name)'"
    }
}
