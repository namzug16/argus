import Foundation

nonisolated public struct RecoveryEvent: Codable, Sendable {
    public enum Outcome: String, Codable, Sendable {
        case resumed, failed
    }

    public var ruleId: String
    public var trigger: String
    public var phase: StepPhase?
    public var stepIndex: Int?
    public var attempt: Int
    public var atMs: Int?
    public var outcome: Outcome
    public var actions: [StepResult]
}
