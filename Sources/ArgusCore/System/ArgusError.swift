import Foundation

/// A typed, agent-facing failure: stable code, concise message, and whatever context locates it.
nonisolated public struct ArgusError: Error, Codable, Sendable {
    public var code: ErrorCode
    public var message: String
    public var selector: String?
    public var condition: String?
    public var jsonPath: String?
    public var hint: String?
    public var candidates: [ElementInfo]?

    public init(
        _ code: ErrorCode, _ message: String, selector: String? = nil, condition: String? = nil,
        jsonPath: String? = nil, hint: String? = nil, candidates: [ElementInfo]? = nil
    ) {
        self.code = code
        self.message = message
        self.selector = selector
        self.condition = condition
        self.jsonPath = jsonPath
        self.hint = hint
        self.candidates = candidates
    }

    public static func wrap(_ error: any Error) -> ArgusError {
        error as? ArgusError ?? ArgusError(.internalError, String(describing: error))
    }
}
