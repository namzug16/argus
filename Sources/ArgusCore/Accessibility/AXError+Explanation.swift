import ApplicationServices

extension AXError {
    /// Plain-language meaning, so an agent can tell a stale element from a hung app.
    var explanation: String {
        switch self {
        case .success: "success"
        case .invalidUIElement: "the element no longer exists (the UI changed after it was found)"
        case .cannotComplete: "the app did not respond in time (busy or hung)"
        case .actionUnsupported: "the element does not support this action"
        case .attributeUnsupported: "the element does not have this attribute"
        case .notImplemented: "the app does not implement this for the element"
        case .apiDisabled: "Accessibility access is disabled for this process"
        case .illegalArgument: "the value was rejected as invalid"
        case .noValue: "the attribute has no value"
        default: "the app reported failure (AXError \(rawValue))"
        }
    }
}
