import Foundation

/// Checks a structurally valid test for problems the schema cannot express: unknown registry
/// names, unparseable shortcuts, removePath outside ownedPaths, duplicate rule ids.
nonisolated struct SemanticValidator {
    let test: LoadedTest
    var diagnostics: [Diagnostic] = []

    static func check(_ test: LoadedTest) -> [Diagnostic] {
        var validator = SemanticValidator(test: test)
        validator.run()
        return validator.diagnostics
    }

    /// `within` references to names the registry does not define.
    static func danglingScopes(_ elements: [String: Selector]) -> [(name: String, missing: String)] {
        elements.keys.sorted().compactMap { name in
            guard case let .registry(scope)? = elements[name]?.within, elements[scope] == nil else { return nil }
            return (name, scope)
        }
    }

    /// Registry names that participate in a `within` cycle.
    static func registryCycles(_ elements: [String: Selector]) -> [String] {
        elements.keys.sorted().filter { start in
            var seen: Set<String> = []
            var current = start
            while case let .registry(next)? = elements[current]?.within {
                if next == start { return true }
                guard seen.insert(next).inserted else { return false }
                current = next
            }
            return false
        }
    }

    /// The filesystem root, the home directory, or any ancestor of it can never be test-owned.
    static func isTooBroad(_ root: URL) -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL
        return root.path == "/" || root.path == home.path || PathResolver.isInside(home, root)
    }

    private mutating func fail(_ code: String, _ message: String, _ path: String, hint: String) {
        diagnostics.append(Diagnostic(code: code, message: message, file: test.file.path, jsonPath: path, hint: hint))
    }

    private mutating func run() {
        let definition = test.definition
        if definition.app.bundleId == nil, definition.app.path == nil {
            fail("MISSING_APP", "app needs a bundleId or a path", "$.app",
                 hint: "Add \"bundleId\": \"com.example.App\" (`argus apps` lists bundle ids) or \"path\": \"path/to/App.app\" (relative to this file).")
        }
        for (index, root) in test.ownedRoots.enumerated() where Self.isTooBroad(root) {
            fail("PATH_NOT_ALLOWED", "ownedPaths entry '\(root.path)' is too broad to be test-owned",
                 JSONPath.index("$.ownedPaths", index),
                 hint: "Use a directory only this test writes to, such as \"./output\"; never /, your home folder, or an ancestor of it.")
        }
        checkSteps(definition.prepare ?? [], "$.prepare")
        checkSteps(definition.steps, "$.steps")
        checkSteps(definition.cleanup ?? [], "$.cleanup")
        if let expect = definition.expect { checkCondition(expect.condition, "$.expect") }
        for (index, invariant) in (definition.invariants ?? []).enumerated() {
            checkCondition(invariant, JSONPath.index("$.invariants", index))
        }
        var ruleIds: Set<String> = []
        for (index, rule) in (definition.recovery?.rules ?? []).enumerated() {
            let path = JSONPath.index("$.recovery.rules", index)
            if !ruleIds.insert(rule.id).inserted {
                fail("DUPLICATE_ID", "Duplicate recovery rule id '\(rule.id)'", "\(path).id", hint: "Give each recovery rule a unique id.")
            }
            checkCondition(rule.when, "\(path).when")
            checkSteps(rule.actions, "\(path).actions")
        }
    }

    private mutating func checkSteps(_ steps: [Step], _ base: String) {
        for (index, step) in steps.enumerated() {
            let path = JSONPath.key(JSONPath.index(base, index), step.action)
            for (targetPath, target) in step.targets(at: path) { checkTarget(target, targetPath) }
            switch step {
            case let .pressKey(press):
                do { _ = try KeyCombo.parse(press.keys) } catch {
                    let error = ArgusError.wrap(error)
                    fail("INVALID_KEYS", error.message, "\(path).keys", hint: error.hint ?? "Use a shortcut like \"cmd+shift+n\".")
                }
            case let .removePath(reference):
                let url = test.resolve(reference.path)
                let allowedRoots = test.ownedRoots.filter { !Self.isTooBroad($0) }
                if !allowedRoots.contains(where: { PathResolver.isInside(url, $0) }) {
                    fail("PATH_NOT_ALLOWED", "removePath '\(url.path)' is not inside any ownedPaths entry", "\(path).path",
                         hint: "Add its test-owned parent directory (\"\(url.deletingLastPathComponent().path)\") to ownedPaths, or fix the path (relative paths resolve against this file's directory).")
                }
            case let .waitFor(timed), let .assert(timed):
                checkProcessMatches(timed.condition, path)
            default:
                break
            }
        }
    }

    private mutating func checkCondition(_ condition: Condition, _ path: String) {
        for (targetPath, target) in condition.targets(at: path) { checkTarget(target, targetPath) }
        checkProcessMatches(condition, path)
    }

    private mutating func checkProcessMatches(_ condition: Condition, _ path: String) {
        switch condition {
        case let .processRunning(match), let .processNotRunning(match):
            if match.bundleId == nil, match.name == nil {
                let key = if case .processRunning = condition { "processRunning" } else { "processNotRunning" }
                fail("MISSING_KEY", "process conditions need a bundleId or a name", JSONPath.key(path, key),
                     hint: "Add \"bundleId\": \"com.example.App\" or \"name\": \"App Name\".")
            }
        case let .all(conditions), let .any(conditions):
            let key = if case .all = condition { "all" } else { "any" }
            for (index, nested) in conditions.enumerated() {
                checkProcessMatches(nested, JSONPath.index(JSONPath.key(path, key), index))
            }
        case let .not(nested):
            checkProcessMatches(nested, JSONPath.key(path, "not"))
        default:
            break
        }
    }

    private mutating func checkTarget(_ target: Target, _ path: String) {
        switch target {
        case let .registry(name):
            if test.registry[name] == nil {
                let hint = if let registryFile = test.registryFile {
                    Suggestions.closest(to: name, in: test.registry.keys).map { "Did you mean '\($0)'?" }
                        ?? "Add \"\(name)\" under \"elements\" in \(registryFile.path) (copy a selector from `argus inspect`), or use an inline selector object."
                } else {
                    "This test has no \"registry\". Add \"registry\": \"app.elements.json\" defining \"\(name)\", or use an inline selector object such as {\"role\": \"AXButton\", \"identifier\": \"…\"}."
                }
                fail("UNKNOWN_SELECTOR", "'\(name)' is not defined in the registry", path, hint: hint)
            }
        case let .inline(selector):
            if selector.constraints.isEmpty {
                fail("EMPTY_SELECTOR", "Inline selector has no fields, so it would match everything", path,
                     hint: "Add at least role plus an identifier, title, or description (copy one from `argus inspect`).")
            }
            if let within = selector.within { checkTarget(within, JSONPath.key(path, "within")) }
        }
    }
}
