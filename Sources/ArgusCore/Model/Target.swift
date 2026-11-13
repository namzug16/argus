import Foundation

/// A step target: a registry name (`"button.save"`) or an inline selector object.
nonisolated public indirect enum Target: Codable, Equatable, Sendable {
    case registry(String)
    case inline(Selector)

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let name = try? container.decode(String.self) {
            self = .registry(name)
        } else {
            self = .inline(try container.decode(Selector.self))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .registry(name): try container.encode(name)
        case let .inline(selector): try container.encode(selector)
        }
    }

    /// Human/agent-readable label used in errors and reports.
    public var label: String {
        switch self {
        case let .registry(name): name
        case let .inline(selector):
            selector.constraints.map { "\($0.0.rawValue)=\($0.1)" }.joined(separator: ",")
                + (selector.within.map { " within \($0.label)" } ?? "")
        }
    }
}
