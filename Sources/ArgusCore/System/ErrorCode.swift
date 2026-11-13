import Foundation

/// Machine-stable error codes. Agents branch on these, so never rename one.
nonisolated public enum ErrorCode: String, Codable, Sendable {
    case invalidArguments = "INVALID_ARGUMENTS"
    case invalidConfiguration = "INVALID_CONFIGURATION"
    case permissionDenied = "PERMISSION_DENIED"
    case appNotFound = "APP_NOT_FOUND"
    case appNotFocused = "APP_NOT_FOCUSED"
    case axUnavailable = "AX_UNAVAILABLE"
    case axActionFailed = "AX_ACTION_FAILED"
    case actionUnsupported = "ACTION_UNSUPPORTED"
    case elementNotFound = "ELEMENT_NOT_FOUND"
    case elementNotReady = "ELEMENT_NOT_READY"
    case ambiguousSelector = "AMBIGUOUS_SELECTOR"
    case conditionNotMet = "CONDITION_NOT_MET"
    case visibilityUndetermined = "VISIBILITY_UNDETERMINED"
    case invariantViolated = "INVARIANT_VIOLATED"
    case unknownDialog = "UNKNOWN_DIALOG"
    case recoveryExhausted = "RECOVERY_EXHAUSTED"
    case recoveryFailed = "RECOVERY_FAILED"
    case strictRecovery = "STRICT_RECOVERY"
    case prepareFailed = "PREPARE_FAILED"
    case pathNotAllowed = "PATH_NOT_ALLOWED"
    case captureFailed = "CAPTURE_FAILED"
    case timeout = "TIMEOUT"
    case ioError = "IO_ERROR"
    case internalError = "INTERNAL_ERROR"
}
