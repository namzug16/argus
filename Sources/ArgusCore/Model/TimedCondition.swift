import Foundation

/// A condition plus its deadline and optional continuous-satisfaction window.
nonisolated public struct TimedCondition: Decodable, Sendable {
    public var condition: Condition
    public var timeoutMs: Int?
    public var stableForMs: Int?

    static let modifierKeys: Set<String> = ["timeoutMs", "stableForMs"]

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        condition = try Condition.decode(from: container, ignoring: Self.modifierKeys)
        timeoutMs = try container.decodeIfPresent(Int.self, forKey: DynamicCodingKey("timeoutMs"))
        stableForMs = try container.decodeIfPresent(Int.self, forKey: DynamicCodingKey("stableForMs"))
    }
}
