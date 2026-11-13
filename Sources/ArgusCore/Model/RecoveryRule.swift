import Foundation

nonisolated public struct RecoveryRule: Decodable, Sendable {
    public enum Resume: String, Decodable, Sendable {
        /// Re-run the interrupted step's readiness checks; never re-dispatches a sent action.
        case retryReadiness
        case fail
    }

    public var id: String
    public var when: Condition
    public var actions: [Step]
    public var resume: Resume
    public var maxAttempts: Int?
}
