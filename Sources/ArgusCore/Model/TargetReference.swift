import Foundation

nonisolated public struct TargetReference: Decodable, Sendable {
    public var target: Target
    public var timeoutMs: Int?
}
