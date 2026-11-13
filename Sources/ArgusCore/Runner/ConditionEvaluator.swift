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
            return Observation(satisfied: count > 0, detail: "no element matches '\(target.label)'")
        case let .notExists(target):
            let count = try matches(target).count
            return Observation(satisfied: count == 0, detail: "\(count) element(s) match '\(target.label)'")
        case let .visible(target):
            guard let node = try unique(target) else { return notFound(target) }
            guard let visible = Visibility.isVisible(node) else {
                throw ArgusError(.visibilityUndetermined, "Cannot determine visibility of '\(target.label)': frame unreadable",
                                 selector: target.label)
            }
            return Observation(satisfied: visible, detail: "'\(target.label)' is not visible")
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
                               detail: "value of '\(check.target.label)' is \(value.map { "\"\($0)\"" } ?? "unavailable")")
        case let .titleEquals(check):
            guard let node = try unique(check.target) else { return notFound(check.target) }
            let title = node.title
            return Observation(satisfied: title == check.title,
                               detail: "title of '\(check.target.label)' is \(title.map { "\"\($0)\"" } ?? "unavailable")")
        case let .textContains(check):
            guard let node = try unique(check.target) else { return notFound(check.target) }
            let texts = [node.value, node.title, node.descriptionText].compactMap(\.self)
            return Observation(satisfied: texts.contains { $0.contains(check.text) },
                               detail: "'\(check.target.label)' text is \(texts.map { "\"\($0)\"" }.joined(separator: ", "))")
        case let .all(conditions):
            for nested in conditions {
                let observation = try evaluate(nested)
                if !observation.satisfied {
                    return Observation(satisfied: false, detail: "\(nested.label): \(observation.detail ?? "not met")")
                }
            }
            return Observation(satisfied: true)
        case let .any(conditions):
            for nested in conditions where try evaluate(nested).satisfied {
                return Observation(satisfied: true)
            }
            return Observation(satisfied: false, detail: "none of \(conditions.count) alternatives hold")
        case let .not(nested):
            return Observation(satisfied: !(try evaluate(nested).satisfied), detail: "\(nested.label) holds")
        case let .fileExists(check):
            return fileCheck(check)
        case let .fileNotExists(reference):
            let url = test.resolve(reference.path)
            return Observation(satisfied: !FileManager.default.fileExists(atPath: url.path), detail: "\(url.path) exists")
        case let .directoryExists(reference):
            let url = test.resolve(reference.path)
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
            return Observation(satisfied: exists, detail: "no directory at \(url.path)")
        case let .processRunning(match):
            return Observation(satisfied: isRunning(match), detail: "no running process matches \(match.label)")
        case let .processNotRunning(match):
            return Observation(satisfied: !isRunning(match), detail: "\(match.label) is running")
        case let .appFocused(expected):
            return Observation(satisfied: app.isFrontmost == expected,
                               detail: expected ? "\(app.label) is not frontmost" : "\(app.label) is frontmost")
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
        Observation(satisfied: false, detail: "no element matches '\(target.label)'")
    }

    private func state(_ target: Target, _ attribute: KeyPath<AXNode, Bool?>, _ name: String) throws -> Observation {
        guard let node = try unique(target) else { return notFound(target) }
        guard let value = node[keyPath: attribute] else {
            return Observation(satisfied: false, detail: "'\(target.label)' does not expose AX\(name.capitalized)")
        }
        return Observation(satisfied: value, detail: "'\(target.label)' is not \(name)")
    }

    private func fileCheck(_ check: Condition.FileCheck) -> Observation {
        let url = test.resolve(check.path)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            return Observation(satisfied: false, detail: "no file at \(url.path)")
        }
        if let expectedSize = check.sizeBytes {
            let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? -1
            if size != expectedSize { return Observation(satisfied: false, detail: "\(url.path) is \(size) bytes, expected \(expectedSize)") }
        }
        guard check.sha256 != nil || check.contentContains != nil else { return Observation(satisfied: true) }
        guard let data = FileManager.default.contents(atPath: url.path) else {
            return Observation(satisfied: false, detail: "cannot read \(url.path)")
        }
        if let expected = check.sha256?.lowercased() {
            let digest = SHA256.hash(data: data).map { byte in
                let hex = String(byte, radix: 16)
                return hex.count == 1 ? "0" + hex : hex
            }.joined()
            if digest != expected { return Observation(satisfied: false, detail: "\(url.path) sha256 is \(digest)") }
        }
        if let needle = check.contentContains, !String(decoding: data, as: UTF8.self).contains(needle) {
            return Observation(satisfied: false, detail: "\(url.path) does not contain \"\(needle)\"")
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
