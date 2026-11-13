import Foundation

nonisolated public enum ArgusExitCode: Int32, Sendable {
    case success = 0
    case testFailed = 1
    case invalidInput = 2
    case blocked = 3
    case runtimeError = 4
    case timedOut = 5
}
