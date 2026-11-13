import Foundation

nonisolated public struct StepResult: Codable, Sendable {
    public var index: Int
    public var phase: StepPhase
    public var action: String
    public var status: StepStatus
    /// Offset from test start, so a report reads as a timeline.
    public var startedAtMs: Int?
    public var durationMs: Int
    public var target: String?
    /// For prepare/reset operations: whether this step changed anything.
    public var changed: Bool?
    public var jsonPath: String?
    /// Where the time went: readinessMs (lookup + actionability) and dispatchMs.
    public var timing: [String: Int]?
    public var detail: String?
    public var error: ArgusError?
}
