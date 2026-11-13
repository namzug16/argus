import Foundation

/// A parsed `*.test.json` file (schema v1).
nonisolated public struct TestDefinition: Decodable, Sendable {
    public var schemaVersion: String
    public var name: String
    public var app: AppSpec
    public var registry: String?
    public var settings: TestSettings?
    public var ownedPaths: [String]?
    public var strictRecovery: Bool?
    public var prepare: [Step]?
    public var steps: [Step]
    public var expect: TimedCondition?
    public var invariants: [Condition]?
    public var recovery: RecoveryPolicy?
    public var cleanup: [Step]?
    public var onFailure: FailureEvidenceOptions?
}
