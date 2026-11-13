import Foundation

/// What an executed action reports back, beyond pass/fail.
struct StepOutcome {
    var target: String?
    var changed: Bool?
    var detail: String?
    var readinessMs: Int?
    var dispatchMs: Int?
}
