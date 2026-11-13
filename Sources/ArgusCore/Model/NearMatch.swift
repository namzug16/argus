import Foundation

/// A live element that almost matches a selector that matched nothing.
nonisolated public struct NearMatch: Codable, Sendable {
    /// The element, including selectorCandidates that would match it uniquely.
    public var element: ElementInfo
    /// Selector fields whose expected value differs: field → the element's actual value ("<none>" if absent).
    public var differences: [String: String]
}
