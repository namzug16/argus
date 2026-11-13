import Foundation

/// The published v1 contracts. `argus schema` emits these; `argus validate` checks against them.
nonisolated public enum Schemas {
    public static let kinds = ["test", "registry", "report"]

    public static func document(kind: String) -> ShapeDocument? {
        switch kind {
        case "test": test
        case "registry": registry
        case "report": report
        default: nil
        }
    }

    static let ms = Shape.described("Milliseconds", .integer(minimum: 0))
    static let target = Shape.ref("target")
    static let path = Shape.described("Path; relative paths resolve against the containing file", .string())

    static let selectorDefinitions: [String: Shape] = [
        "target": .described("Registry element name, or an inline selector", .stringOrObject(.ref("selector"))),
        "selector": .described("Exact-match AX selector; every present field must equal the element's value", .object([
            "role": .string(), "subrole": .string(), "identifier": .string(), "title": .string(),
            "description": .string(), "value": .string(), "placeholder": .string(),
            "within": .described("Ancestor scope; must resolve to exactly one element", target),
        ])),
    ]

    static let conditionTags: [String: Shape] = [
        "exists": target, "notExists": target, "visible": target,
        "enabled": target, "focused": target, "selected": target,
        "valueEquals": .object(["target": target, "value": .string()], required: ["target", "value"]),
        "titleEquals": .object(["target": target, "title": .string()], required: ["target", "title"]),
        "textContains": .described("Value, title, or description contains text",
                                   .object(["target": target, "text": .string()], required: ["target", "text"])),
        "all": .described("All hold simultaneously", .array(.ref("condition"), minItems: 1)),
        "any": .described("At least one holds", .array(.ref("condition"), minItems: 1)),
        "not": .ref("condition"),
        "fileExists": .object([
            "path": path, "sizeBytes": .integer(), "sha256": .string(), "contentContains": .string(),
        ], required: ["path"]),
        "fileNotExists": .object(["path": path], required: ["path"]),
        "directoryExists": .object(["path": path], required: ["path"]),
        "processRunning": .described("Match by bundleId and/or name", .object(["bundleId": .string(), "name": .string()])),
        "processNotRunning": .object(["bundleId": .string(), "name": .string()]),
        "appFocused": .described("Whether the app under test is frontmost", .boolean),
    ]

    static let stepTags: [String: Shape] = [
        "launchApp": .described("Launch if not running (idempotent) and wait until it exposes a window",
                                .object(["waitReadyMs": ms])),
        "closeApp": .object(["timeoutMs": ms, "force": .boolean]),
        "focusApp": .object([:]),
        "click": .described("AX press by default; strategy \"mouse\" clicks the live center",
                            .object(["target": target, "strategy": .string(enumValues: ["ax", "mouse"]), "timeoutMs": ms],
                                    required: ["target"])),
        "doubleClick": .object(["target": target, "strategy": .string(enumValues: ["mouse"]), "timeoutMs": ms],
                               required: ["target", "strategy"]),
        "menuClick": .described("Menu bar path by exact titles, e.g. [\"File\", \"New\"]",
                                .object(["path": .array(.string(), minItems: 1), "timeoutMs": ms], required: ["path"])),
        "typeText": .described("Focus target then type keystrokes; strategy \"setValue\" writes AXValue directly",
                               .object([
                                   "target": target, "text": .string(), "strategy": .string(enumValues: ["keys", "setValue"]),
                                   "sensitive": .described("Mask the text in reports and logs", .boolean), "timeoutMs": ms,
                               ], required: ["target", "text"])),
        "clearText": .object(["target": target, "timeoutMs": ms], required: ["target"]),
        "pressKey": .described("Shortcut such as \"cmd+shift+n\" or \"return\"", .object(["keys": .string()], required: ["keys"])),
        "scroll": .object([
            "target": target, "direction": .string(enumValues: ["up", "down", "left", "right"]),
            "amount": .described("Lines (default 3)", .integer(minimum: 1)),
            "strategy": .string(enumValues: ["mouse"]), "timeoutMs": ms,
        ], required: ["target", "direction", "strategy"]),
        "drag": .object(["from": target, "to": target, "strategy": .string(enumValues: ["mouse"]), "timeoutMs": ms],
                        required: ["from", "to", "strategy"]),
        "waitFor": .described("Wait until the condition holds (default timeout: settings.assertionTimeoutMs)", .ref("timedCondition")),
        "assert": .described("Condition must hold now, or within timeoutMs", .ref("timedCondition")),
        "wait": .described("Fixed delay; prefer waitFor", .object(["ms": ms], required: ["ms"])),
        "removePath": .described("Delete a file/directory; only allowed inside ownedPaths",
                                 .object(["path": path], required: ["path"])),
    ]

    static let test = ShapeDocument(
        id: "https://argus.dev/schema/test/1",
        title: "argus test",
        root: .object([
            "schemaVersion": .string(enumValues: ["1"]),
            "name": .string(),
            "app": .described("Provide bundleId, path to a .app, or both", .object(["bundleId": .string(), "path": path])),
            "registry": .described("Path to a *.elements.json registry", path),
            "settings": .object([
                "actionTimeoutMs": ms, "assertionTimeoutMs": ms, "testTimeoutMs": ms,
                "pollIntervalMs": .described("Milliseconds", .integer(minimum: 10)),
                "stableForMs": .described("Frame stability required before mouse interactions", .integer(minimum: 0)),
            ]),
            "ownedPaths": .described("Test-owned directories removePath may delete inside", .array(path)),
            "strictRecovery": .described("Any recovery makes the test non-passing", .boolean),
            "prepare": .described("Runs first; any failure marks the test blocked", .array(.ref("step"))),
            "steps": .array(.ref("step")),
            "expect": .described("Final expectation (default timeout: settings.assertionTimeoutMs)", .ref("timedCondition")),
            "invariants": .described("Conditions that must hold throughout prepare, steps, and expect", .array(.ref("condition"))),
            "recovery": .object([
                "maxRecoveries": .integer(),
                "rules": .array(.object([
                    "id": .string(),
                    "when": .ref("condition"),
                    "actions": .array(.ref("step"), minItems: 1),
                    "resume": .string(enumValues: ["retryReadiness", "fail"]),
                    "maxAttempts": .integer(minimum: 1),
                ], required: ["id", "when", "actions", "resume"])),
            ]),
            "cleanup": .described("Always runs last; failures never change the test status", .array(.ref("step"))),
            "onFailure": .object(["screenshot": .boolean, "annotateScreenshot": .boolean, "accessibilityTree": .boolean]),
        ], required: ["schemaVersion", "name", "app", "steps"]),
        definitions: selectorDefinitions.merging([
            "step": .tagged(stepTags),
            "condition": .tagged(conditionTags),
            "timedCondition": .tagged(conditionTags, extra: ["timeoutMs": ms, "stableForMs": ms]),
        ]) { first, _ in first })

    static let registry = ShapeDocument(
        id: "https://argus.dev/schema/registry/1",
        title: "argus element registry",
        root: .object([
            "schemaVersion": .string(enumValues: ["1"]),
            "elements": .described("Logical name → selector", .map(.ref("selector"))),
        ], required: ["schemaVersion", "elements"]),
        definitions: selectorDefinitions)

    static let statuses = Shape.string(enumValues: ["passed", "failed", "error", "blocked", "timed_out"])

    static let report = ShapeDocument(
        id: "https://argus.dev/schema/report/1",
        title: "argus report (single test or suite)",
        root: .tagged([
            "test": .string(),
            "suite": .string(),
        ], extra: [
            "schemaVersion": .string(enumValues: ["1"]),
            "file": .string(),
            "status": statuses,
            "startedAt": .string(),
            "durationMs": ms,
            "recovered": .boolean,
            "recoveries": .array(.ref("recoveryEvent")),
            "prepare": .array(.ref("stepResult")),
            "steps": .array(.ref("stepResult")),
            "expect": .ref("stepResult"),
            "cleanup": .array(.ref("stepResult")),
            "error": .ref("error"),
            "artifacts": .ref("evidence"),
            "artifactsDirectory": .string(),
            "counts": .map(.integer()),
            "tests": .array(.ref("testReport")),
        ]),
        definitions: selectorDefinitions.merging(reportDefinitions) { first, _ in first })

    static let reportDefinitions: [String: Shape] = [
        "testReport": .object([
            "schemaVersion": .string(enumValues: ["1"]), "test": .string(), "file": .string(), "status": statuses,
            "startedAt": .string(), "durationMs": ms, "recovered": .boolean,
            "recoveries": .array(.ref("recoveryEvent")), "prepare": .array(.ref("stepResult")),
            "steps": .array(.ref("stepResult")), "expect": .ref("stepResult"), "cleanup": .array(.ref("stepResult")),
            "error": .ref("error"), "artifacts": .ref("evidence"), "artifactsDirectory": .string(),
        ], required: ["schemaVersion", "test", "status", "durationMs", "recovered"]),
        "stepResult": .object([
            "index": .integer(), "phase": .string(enumValues: ["prepare", "steps", "expect", "cleanup", "recovery"]),
            "action": .string(), "status": .string(enumValues: ["passed", "failed", "error", "timed_out", "skipped"]),
            "startedAtMs": ms, "durationMs": ms, "target": .string(), "changed": .boolean, "jsonPath": .string(),
            "timing": .map(.integer()), "detail": .string(), "error": .ref("error"),
        ], required: ["index", "phase", "action", "status", "durationMs"]),
        "recoveryEvent": .object([
            "ruleId": .string(), "trigger": .string(), "phase": .string(), "stepIndex": .integer(),
            "attempt": .integer(minimum: 1), "atMs": ms, "outcome": .string(enumValues: ["resumed", "failed"]),
            "actions": .array(.ref("stepResult")),
        ], required: ["ruleId", "trigger", "attempt", "outcome"]),
        "error": .object([
            "code": .string(), "message": .string(), "selector": .string(), "condition": .string(),
            "jsonPath": .string(), "hint": .string(), "expected": .string(), "actual": .string(),
            "candidates": .array(.ref("element")),
            "nearMatches": .array(.object(["element": .ref("element"), "differences": .map(.string())])),
        ], required: ["code", "message", "hint"]),
        "evidence": .object([
            "screenshot": .string(), "annotatedScreenshot": .string(), "annotations": .string(),
            "accessibilityTree": .string(), "bounds": .ref("rect"), "errors": .array(.ref("error")),
        ]),
        "rect": .object(["x": .number, "y": .number, "width": .number, "height": .number]),
        "element": .object([
            "snapshotId": .string(), "parentId": .string(), "role": .string(), "subrole": .string(),
            "identifier": .string(), "title": .string(), "description": .string(), "value": .string(),
            "placeholder": .string(), "enabled": .boolean, "focused": .boolean, "selected": .boolean,
            "bounds": .ref("rect"), "actions": .array(.string()), "window": .string(), "readError": .string(),
            "selectorCandidates": .array(.object([
                "selector": .ref("selector"), "unique": .boolean, "matchCount": .integer(), "stability": .string(),
            ])),
            "children": .array(.ref("element")),
        ], required: ["snapshotId"]),
    ]
}
