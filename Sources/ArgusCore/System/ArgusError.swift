import Foundation

/// A typed, agent-facing failure: stable code, concise message, and whatever context locates it.
nonisolated public struct ArgusError: Error, Codable, Sendable {
    public var code: ErrorCode
    public var message: String
    public var selector: String?
    public var condition: String?
    public var jsonPath: String?
    /// The next step to take. Always present: falls back to the code's default remediation.
    public var hint: String?
    /// What the test asked for and what was observed, for condition failures.
    public var expected: String?
    public var actual: String?
    /// Elements that matched an ambiguous selector, or the dialog that interrupted the test.
    public var candidates: [ElementInfo]?
    /// For a selector that matched nothing: the closest live elements and how they differ.
    public var nearMatches: [NearMatch]?

    public init(
        _ code: ErrorCode, _ message: String, selector: String? = nil, condition: String? = nil,
        jsonPath: String? = nil, hint: String? = nil, expected: String? = nil, actual: String? = nil,
        candidates: [ElementInfo]? = nil, nearMatches: [NearMatch]? = nil
    ) {
        self.code = code
        self.message = message
        self.selector = selector
        self.condition = condition
        self.jsonPath = jsonPath
        self.hint = hint ?? code.defaultHint
        self.expected = expected
        self.actual = actual
        self.candidates = candidates
        self.nearMatches = nearMatches
    }

    public static func wrap(_ error: any Error) -> ArgusError {
        error as? ArgusError ?? ArgusError(.internalError, String(describing: error))
    }
}
