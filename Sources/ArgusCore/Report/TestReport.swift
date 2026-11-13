import Foundation

nonisolated public struct TestReport: Codable, Sendable {
    public var schemaVersion = "1"
    public var test: String
    public var file: String?
    public var status: TestStatus
    public var startedAt: String?
    public var durationMs: Int
    /// Independent of `status`: a recovered interruption never proves the app behaved.
    public var recovered: Bool
    public var recoveries: [RecoveryEvent]?
    public var prepare: [StepResult]?
    public var steps: [StepResult]?
    public var expect: StepResult?
    public var cleanup: [StepResult]?
    public var error: ArgusError?
    public var artifacts: EvidencePaths?
    public var artifactsDirectory: String?
}
