import Foundation

nonisolated public struct SuiteReport: Codable, Sendable {
    public var schemaVersion = "1"
    public var suite: String
    public var status: TestStatus
    public var durationMs: Int
    public var counts: [String: Int]
    public var tests: [TestReport]
    public var artifactsDirectory: String?

    public init(suite: String, tests: [TestReport], durationMs: Int, artifactsDirectory: String?) {
        self.suite = suite
        self.tests = tests
        self.durationMs = durationMs
        self.artifactsDirectory = artifactsDirectory
        status = TestStatus.worst(tests.map(\.status))
        counts = Dictionary(grouping: tests, by: \.status.rawValue).mapValues(\.count)
    }
}
