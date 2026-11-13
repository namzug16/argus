import Foundation

/// Aborts the current phase with the test-level status it implies.
nonisolated struct StepFailure: Error {
    var status: TestStatus
    var error: ArgusError

    var stepStatus: StepStatus {
        switch status {
        case .timedOut: .timedOut
        case .error: .error
        default: .failed
        }
    }
}
