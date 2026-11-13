import ApplicationServices
import Foundation

nonisolated public struct SelectorCandidate: Codable, Sendable {
    public var selector: Selector
    public var unique: Bool
    public var matchCount: Int
    public var stability: String
}
