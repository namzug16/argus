import AppKit
import CryptoKit
import Foundation

/// Evaluates conditions against live AX/filesystem/process state. Throws only for problems
/// that waiting cannot fix (ambiguous selectors, undeterminable visibility).
struct ConditionEvaluator {
    let engine: SelectorEngine
    let app: AppController
    let test: LoadedTest

    func evaluate(_ condition: Condition) throws -> Observation {
        switch condition {
        case let .exists(target):
            let count = try matches(target).count
            return Observation(satisfied: count > 0, detail: "no element matches '\(target.label)'",
                               expected: "at least 1 matching element", actual: "0 matching elements",
                               missingTarget: count == 0 ? target : nil)
        case let .notExists(target):
            let count = try matches(target).count
            return Observation(satisfied: count == 0, detail: "\(count) element(s) still match '\(target.label)'",
                               expected: "0 matching elements", actual: "\(count) matching element(s)")
        case let .visible(target):
            guard let node = try unique(target) else { return notFound(target) }
            guard let visible = Visibility.isVisible(node) else {
                throw ArgusError(.visibilityUndetermined, "Cannot determine visibility of '\(target.label)': it exposes no frame",
                                 selector: target.label)
            }
            return Observation(satisfied: visible, detail: "'\(target.label)' is hidden, minimized, or off-screen",
                               expected: "visible", actual: visible ? "visible" : "not visible (frame: \(node.frame.map(describe) ?? "none"))")
        case let .enabled(target):
            return try state(target, \.enabled, "enabled")
        case let .focused(target):
            return try state(target, \.focused, "focused")
        case let .selected(target):
            return try state(target, \.selected, "selected")
        case let .valueEquals(check):
            guard let node = try unique(check.target) else { return notFound(check.target) }
            let value = node.value
            return Observation(satisfied: value == check.value,
                               detail: "value of '\(check.target.label)' differs",
                               expected: quoted(check.value), actual: value.map(quoted) ?? "no AXValue")
        case let .titleEquals(check):
            guard let node = try unique(check.target) else { return notFound(check.target) }
            let title = node.title
            return Observation(satisfied: title == check.title,
                               detail: "title of '\(check.target.label)' differs",
                               expected: quoted(check.title), actual: title.map(quoted) ?? "no AXTitle")
        case let .textContains(check):
            guard let node = try unique(check.target) else { return notFound(check.target) }
            let texts = [("value", node.value), ("title", node.title), ("description", node.descriptionText)]
                .compactMap { name, text in text.map { (name, $0) } }
            return Observation(satisfied: texts.contains { $0.1.contains(check.text) },
                               detail: "no text of '\(check.target.label)' contains \(quoted(check.text))",
                               expected: "value, title, or description containing \(quoted(check.text))",
                               actual: texts.isEmpty ? "no text attributes" : texts.map { "\($0.0) \(quoted($0.1))" }.joined(separator: ", "))
        case let .all(conditions):
            for nested in conditions {
                var observation = try evaluate(nested)
                if !observation.satisfied {
                    observation.detail = "\(nested.label): \(observation.detail ?? "not met")"
                    return observation
                }
            }
            return Observation(satisfied: true)
        case let .any(conditions):
            var observations: [Observation] = []
            for nested in conditions {
                let observation = try evaluate(nested)
                if observation.satisfied { return observation }
                observations.append(observation)
            }
            return Observation(satisfied: false, detail: "none of \(conditions.count) alternatives hold",
                               expected: "any of: \(conditions.map(\.label).joined(separator: "; "))",
                               actual: zip(conditions, observations).map { "\($0.label) → \($1.actual ?? "false")" }.joined(separator: "; "))
        case let .not(nested):
            let inner = try evaluate(nested)
            return Observation(satisfied: !inner.satisfied, detail: "\(nested.label) holds",
                               expected: "\(nested.label) to be false", actual: "\(nested.label) holds")
        case let .fileExists(check):
            return fileCheck(check)
        case let .fileNotExists(reference):
            let url = test.resolve(reference.path)
            let exists = FileManager.default.fileExists(atPath: url.path)
            return Observation(satisfied: !exists, detail: "\(url.path) exists",
                               expected: "nothing at \(url.path)", actual: "\(url.path) exists")
        case let .directoryExists(reference):
            let url = test.resolve(reference.path)
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
            return Observation(satisfied: exists && isDirectory.boolValue, detail: "no directory at \(url.path)",
                               expected: "a directory at \(url.path)", actual: exists ? "a file, not a directory" : "nothing there")
        case let .processRunning(match):
            return Observation(satisfied: isRunning(match), detail: "no running process matches \(match.label)",
                               expected: "\(match.label) running", actual: "not running")
        case let .processNotRunning(match):
            return Observation(satisfied: !isRunning(match), detail: "\(match.label) is running",
                               expected: "\(match.label) not running", actual: "running")
        case let .appFocused(expected):
            let frontmost = NSWorkspace.shared.frontmostApplication
            let actual = frontmost.map { "frontmost app is \($0.localizedName ?? "?") (\($0.bundleIdentifier ?? "no bundle id"))" } ?? "no frontmost app"
            return Observation(satisfied: app.isFrontmost == expected,
                               detail: expected ? "\(app.label) is not frontmost" : "\(app.label) is frontmost",
                               expected: expected ? "\(app.label) frontmost" : "\(app.label) not frontmost", actual: actual)
        }
    }

    private func matches(_ target: Target) throws -> [AXNode] {
        guard let root = app.root else { return [] }
        return try engine.resolveAll(target, root: root)
    }

    private func unique(_ target: Target) throws -> AXNode? {
        guard let root = app.root else { return nil }
        return try engine.resolveUnique(target, root: root)
    }

    private func notFound(_ target: Target) -> Observation {
        Observation(satisfied: false, detail: "no element matches '\(target.label)'",
                    expected: "an element matching '\(target.label)'", actual: "no matching element", missingTarget: target)
    }

    private func quoted(_ text: String) -> String { "\"\(text)\"" }

    private func describe(_ rect: Rect) -> String { "x \(Int(rect.x)), y \(Int(rect.y)), \(Int(rect.width))×\(Int(rect.height))" }

    private func state(_ target: Target, _ attribute: KeyPath<AXNode, Bool?>, _ name: String) throws -> Observation {
        guard let node = try unique(target) else { return notFound(target) }
        guard let value = node[keyPath: attribute] else {
            return Observation(satisfied: false, detail: "'\(target.label)' does not expose AX\(name.capitalized)",
                               expected: name, actual: "AX\(name.capitalized) not exposed by this element")
        }
        return Observation(satisfied: value, detail: "'\(target.label)' is not \(name)", expected: name, actual: "not \(name)")
    }

    private func fileCheck(_ check: Condition.FileCheck) -> Observation {
        let url = test.resolve(check.path)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            return Observation(satisfied: false, detail: "no file at \(url.path)", expected: "a file at \(url.path)",
                               actual: isDirectory.boolValue ? "a directory, not a file" : "nothing there")
        }
        if let expectedSize = check.sizeBytes {
            let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? -1
            if size != expectedSize {
                return Observation(satisfied: false, detail: "\(url.path) has the wrong size",
                                   expected: "\(expectedSize) bytes", actual: "\(size) bytes")
            }
        }
        guard check.sha256 != nil || check.contentContains != nil else { return Observation(satisfied: true) }
        guard let data = FileManager.default.contents(atPath: url.path) else {
            return Observation(satisfied: false, detail: "cannot read \(url.path)", expected: "a readable file", actual: "unreadable")
        }
        if let expected = check.sha256?.lowercased() {
            let digest = SHA256.hash(data: data).map { byte in
                let hex = String(byte, radix: 16)
                return hex.count == 1 ? "0" + hex : hex
            }.joined()
            if digest != expected {
                return Observation(satisfied: false, detail: "\(url.path) has different contents",
                                   expected: "sha256 \(expected)", actual: "sha256 \(digest)")
            }
        }
        if let needle = check.contentContains, !String(decoding: data, as: UTF8.self).contains(needle) {
            let preview = String(String(decoding: data.prefix(200), as: UTF8.self))
            return Observation(satisfied: false, detail: "\(url.path) does not contain the expected text",
                               expected: "contents containing \(quoted(needle))", actual: "contents start with \(quoted(preview))")
        }
        return Observation(satisfied: true)
    }

    private func isRunning(_ match: Condition.ProcessMatch) -> Bool {
        NSWorkspace.shared.runningApplications.contains { app in
            !app.isTerminated
                && (match.bundleId == nil || app.bundleIdentifier == match.bundleId)
                && (match.name == nil || app.localizedName == match.name)
        }
    }
}
