import Foundation

nonisolated public enum TestStatus: String, Codable, Sendable {
    case passed, failed, error, blocked
    case timedOut = "timed_out"

    public var exitCode: ArgusExitCode {
        switch self {
        case .passed: .success
        case .failed: .testFailed
        case .error: .runtimeError
        case .blocked: .blocked
        case .timedOut: .timedOut
        }
    }

    /// Suite exit precedence: infrastructure problems outrank plain assertion failures.
    var severity: Int {
        switch self {
        case .passed: 0
        case .failed: 1
        case .blocked: 2
        case .timedOut: 3
        case .error: 4
        }
    }

    public static func worst(_ statuses: [TestStatus]) -> TestStatus {
        statuses.max { $0.severity < $1.severity } ?? .passed
    }
}
