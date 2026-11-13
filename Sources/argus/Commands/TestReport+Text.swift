import ArgusCore
import Foundation

extension TestReport: TextRenderable {
    var text: String {
        var lines = ["\(status.rawValue.uppercased()) \(test) (\(durationMs) ms)"]
        let results = (prepare ?? []) + (steps ?? []) + (expect.map { [$0] } ?? []) + (cleanup ?? [])
        for result in results {
            var line = "  \(result.status == .passed ? "✓" : "✗") \(result.phase.rawValue)[\(result.index)] \(result.action)"
            if let target = result.target { line += " \(target)" }
            line += " (\(result.durationMs) ms)"
            if let detail = result.detail, detail.hasPrefix("dry run") { line += " — \(detail)" }
            if let error = result.error {
                line += "\n      \(error.code.rawValue): \(error.message)" + ErrorText.details(error, indent: "      ")
            }
            lines.append(line)
        }
        for event in recoveries ?? [] {
            lines.append("  ↺ recovery '\(event.ruleId)' (\(event.trigger)) \(event.outcome.rawValue)")
        }
        if let error, !results.contains(where: { $0.error != nil }) {
            lines.append("  \(error.code.rawValue): \(error.message)" + ErrorText.details(error, indent: "  "))
        }
        if let artifactsDirectory { lines.append("  artifacts: \(artifactsDirectory)") }
        return lines.joined(separator: "\n")
    }
}
