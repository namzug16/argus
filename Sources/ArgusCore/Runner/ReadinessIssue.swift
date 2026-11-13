import Foundation

/// The last reason a target was not yet actionable; becomes the timeout error.
enum ReadinessIssue {
    case appNotRunning, notFound, disabled, notVisible, appNotFocused, noBounds, moving

    func failure(_ target: String, timeoutMs: Int) -> StepFailure {
        let (code, message): (ErrorCode, String) = switch self {
        case .appNotRunning: (.appNotFound, "The app under test is not running")
        case .notFound: (.elementNotFound, "No element matching '\(target)' appeared within \(timeoutMs) ms")
        case .disabled: (.elementNotReady, "'\(target)' stayed disabled for \(timeoutMs) ms")
        case .notVisible: (.elementNotReady, "'\(target)' stayed hidden, minimized, or off-screen for \(timeoutMs) ms")
        case .appNotFocused: (.appNotFocused, "The app under test was not frontmost within \(timeoutMs) ms")
        case .noBounds: (.elementNotReady, "'\(target)' has no on-screen bounds for a mouse interaction")
        case .moving: (.elementNotReady, "'\(target)' frame did not stabilize within \(timeoutMs) ms")
        }
        let hint: String? = switch self {
        case .appNotFocused: "Add a focusApp step or a recovery rule on {\"appFocused\": false}"
        case .notFound: "Run `argus inspect` to check the selector against the live UI"
        default: nil
        }
        return StepFailure(status: .timedOut, error: ArgusError(code, message, selector: target, hint: hint))
    }
}
