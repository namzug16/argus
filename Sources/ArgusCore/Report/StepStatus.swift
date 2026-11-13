import Foundation

nonisolated public enum StepStatus: String, Codable, Sendable {
    case passed, failed, error, skipped
    case timedOut = "timed_out"
}
