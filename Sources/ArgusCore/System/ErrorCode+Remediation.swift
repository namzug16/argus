import Foundation

nonisolated extension ErrorCode {
    /// What to do next when a call site has nothing more specific to say. Every error carries
    /// a hint, so an agent always has an actionable next step.
    public var defaultHint: String {
        switch self {
        case .invalidArguments:
            "Fix the command line; run `argus <command> --help` for the exact syntax."
        case .invalidConfiguration:
            "Fix the test or registry file, then run `argus validate <file>` until it reports valid."
        case .permissionDenied:
            "Grant the permission to the terminal running argus in System Settings → Privacy & Security, restart the terminal, then run `argus doctor`."
        case .appNotFound:
            "Check app.bundleId / app.path (relative to the test file), or add a launchApp step to prepare. `argus apps` lists running apps."
        case .appNotFocused:
            "Add a focusApp step before keyboard or mouse input, or a recovery rule: {\"when\": {\"appFocused\": false}, \"actions\": [{\"focusApp\": {}}], \"resume\": \"retryReadiness\"}."
        case .axUnavailable:
            "The app is not answering Accessibility queries: wait for it to finish launching (launchApp waitReadyMs), or check it is not hung."
        case .axActionFailed:
            "The app rejected the Accessibility action. Check the element is enabled and interactable with `argus inspect`, or try \"strategy\": \"mouse\"."
        case .actionUnsupported:
            "This element does not support the AX action. Use \"strategy\": \"mouse\" to click its center, or target a different element (`argus inspect` lists each element's actions)."
        case .elementNotFound:
            "Compare the selector with the live UI: see nearMatches, or run `argus inspect --app <app>` and copy a unique selectorCandidates entry. If the element appears later, wait for it first with waitFor."
        case .elementNotReady:
            "The element exists but is not actionable yet (disabled, hidden, off-screen, or moving). Wait for the state that enables it, e.g. waitFor {\"enabled\": target}, or raise timeoutMs."
        case .ambiguousSelector:
            "Make the selector match exactly one element: add an identifier, title, or description from the candidates, or scope it with \"within\"."
        case .conditionNotMet:
            "Compare expected with actual. If actual is the correct behavior, update the test; if the app is just slow, raise timeoutMs; otherwise the app has a bug — inspect the failure screenshot and AX dump."
        case .visibilityUndetermined:
            "The element exposes no frame, so visibility cannot be decided. Assert exists or a value instead of visible."
        case .invariantViolated:
            "A condition declared in invariants stopped holding. Look at the failure evidence to see what changed; if the state is legitimate, relax or remove the invariant."
        case .unknownDialog:
            "An unexpected dialog appeared and was left untouched. If it is a real problem, fix the app or test setup. If it is expected, add a registry element with an identifier inside it and a recovery rule that dismisses it."
        case .recoveryExhausted:
            "The interruption kept coming back. Fix its cause, or raise maxAttempts on the rule / recovery.maxRecoveries."
        case .recoveryFailed:
            "A recovery rule's actions failed or it is configured with resume: fail. See the recovery event's actions in the report."
        case .strictRecovery:
            "Recoveries happened while strictRecovery is true. Remove the interruption's cause, or set strictRecovery to false."
        case .pathNotAllowed:
            "removePath may only delete inside ownedPaths. Add the containing test-owned directory to ownedPaths (never /, your home folder, or an ancestor of it)."
        case .captureFailed:
            "Screenshots need Screen Recording permission and an on-screen, unminimized window. Run `argus doctor`."
        case .timeout:
            "The overall deadline passed. Raise settings.testTimeoutMs (or --timeout), or find the step that is slow in the report timings."
        case .fileNotFound:
            "Check the path: relative paths resolve against the directory of the test file, not the current directory. Create the fixture or fix the path."
        case .ioError:
            "Check that the path exists, is writable, and is not in use."
        case .internalError:
            "This is an argus bug. Retry once; if it persists, report it with the command and report.json."
        }
    }
}
