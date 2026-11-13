import Foundation

/// The last reason a target was not yet actionable; becomes the timeout error.
enum ReadinessIssue {
    case appNotRunning, notFound, disabled, notVisible, appNotFocused, noBounds, moving

    func failure(_ target: String, timeoutMs: Int, diagnosis: (message: String?, nearMatches: [NearMatch])? = nil) -> StepFailure {
        let scopeNote = diagnosis?.message.map { " (\($0))" } ?? ""
        let nearMatches = diagnosis.flatMap { $0.nearMatches.isEmpty ? nil : $0.nearMatches }
        let (code, message, hint): (ErrorCode, String, String) = switch self {
        case .appNotRunning:
            (.appNotFound, "The app under test is not running, so '\(target)' cannot be found",
             "Add {\"launchApp\": {}} to prepare, or check whether the app crashed or quit during the test.")
        case .notFound where nearMatches != nil:
            (.elementNotFound, "No element matching '\(target)' appeared within \(timeoutMs) ms\(scopeNote)",
             "nearMatches lists similar live elements, what differs, and selectors that match them uniquely; fix the selector or registry entry. If the element only appears later, wait for it with waitFor or raise timeoutMs.")
        case .notFound:
            (.elementNotFound, "No element matching '\(target)' appeared within \(timeoutMs) ms\(scopeNote), and nothing similar is on screen",
             "The UI is probably not in the state this step expects: check the failure screenshot, make sure an earlier step navigated here, or run `argus inspect --app <app>` to see what exists.")
        case .disabled:
            (.elementNotReady, "'\(target)' exists but stayed disabled (AXEnabled = false) for \(timeoutMs) ms",
             "Something must enable it first, such as filling a required field or finishing a previous operation. Add that step, or waitFor {\"enabled\": \"\(target)\"} with a longer timeoutMs.")
        case .notVisible:
            (.elementNotReady, "'\(target)' exists but stayed hidden, minimized, or off-screen for \(timeoutMs) ms",
             "Bring it on screen first: scroll its container, restore or move the window, or switch to the tab or view that shows it.")
        case .appNotFocused:
            (.appNotFocused, "The app under test was not frontmost for \(timeoutMs) ms; keyboard and mouse input require focus", ErrorCode.appNotFocused.defaultHint)
        case .noBounds:
            (.elementNotReady, "'\(target)' has no on-screen frame, which mouse interactions need",
             "Use the default AX strategy (omit \"strategy\") for click, or make the element visible first.")
        case .moving:
            (.elementNotReady, "'\(target)' kept moving for \(timeoutMs) ms (its frame never stayed still for settings.stableForMs)",
             "Wait for the animation or layout change to finish with a waitFor on the final state, or lower settings.stableForMs.")
        }
        return StepFailure(status: .timedOut, error: ArgusError(code, message, selector: target, hint: hint, nearMatches: nearMatches))
    }
}
