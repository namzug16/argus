import Foundation

/// An observable state: AX element state, filesystem/process side effects, or a combination.
nonisolated public indirect enum Condition: Decodable, Sendable {
    case exists(Target)
    case notExists(Target)
    case visible(Target)
    case enabled(Target)
    case focused(Target)
    case selected(Target)
    case valueEquals(ValueEquals)
    case textContains(TextContains)
    case all([Condition])
    case any([Condition])
    case not(Condition)
    case fileExists(FileCheck)
    case fileNotExists(PathReference)
    case directoryExists(PathReference)
    case processRunning(ProcessMatch)
    case processNotRunning(ProcessMatch)
    case appFocused(Bool)

    public struct ValueEquals: Decodable, Sendable {
        public var target: Target
        public var value: String
    }

    public struct TextContains: Decodable, Sendable {
        public var target: Target
        public var text: String
    }

    public struct FileCheck: Decodable, Sendable {
        public var path: String
        public var sizeBytes: Int?
        public var sha256: String?
        public var contentContains: String?
    }

    public struct ProcessMatch: Decodable, Sendable {
        public var bundleId: String?
        public var name: String?

        var label: String { bundleId ?? name ?? "?" }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        self = try Self.decode(from: container, ignoring: [])
    }

    static func decode(from container: KeyedDecodingContainer<DynamicCodingKey>, ignoring: Set<String>) throws -> Condition {
        let key = try container.variantKey(ignoring: ignoring)
        func value<T: Decodable>(_: T.Type = T.self) throws -> T { try container.decode(T.self, forKey: key) }
        return switch key.stringValue {
        case "exists": .exists(try value())
        case "notExists": .notExists(try value())
        case "visible": .visible(try value())
        case "enabled": .enabled(try value())
        case "focused": .focused(try value())
        case "selected": .selected(try value())
        case "valueEquals": .valueEquals(try value())
        case "textContains": .textContains(try value())
        case "all": .all(try value())
        case "any": .any(try value())
        case "not": .not(try value())
        case "fileExists": .fileExists(try value())
        case "fileNotExists": .fileNotExists(try value())
        case "directoryExists": .directoryExists(try value())
        case "processRunning": .processRunning(try value())
        case "processNotRunning": .processNotRunning(try value())
        case "appFocused": .appFocused(try value())
        default:
            throw DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: "Unknown condition '\(key.stringValue)'")
        }
    }

    /// Compact rendering for errors and reports, e.g. `all(exists(window.edit), notExists(dialog.new))`.
    public var label: String {
        switch self {
        case let .exists(target): "exists(\(target.label))"
        case let .notExists(target): "notExists(\(target.label))"
        case let .visible(target): "visible(\(target.label))"
        case let .enabled(target): "enabled(\(target.label))"
        case let .focused(target): "focused(\(target.label))"
        case let .selected(target): "selected(\(target.label))"
        case let .valueEquals(check): "valueEquals(\(check.target.label), \"\(check.value)\")"
        case let .textContains(check): "textContains(\(check.target.label), \"\(check.text)\")"
        case let .all(conditions): "all(\(conditions.map(\.label).joined(separator: ", ")))"
        case let .any(conditions): "any(\(conditions.map(\.label).joined(separator: ", ")))"
        case let .not(condition): "not(\(condition.label))"
        case let .fileExists(check): "fileExists(\(check.path))"
        case let .fileNotExists(check): "fileNotExists(\(check.path))"
        case let .directoryExists(check): "directoryExists(\(check.path))"
        case let .processRunning(match): "processRunning(\(match.label))"
        case let .processNotRunning(match): "processNotRunning(\(match.label))"
        case let .appFocused(expected): "appFocused(\(expected))"
        }
    }

    /// Every target referenced, including nested conditions (for semantic validation).
    public var targets: [Target] {
        switch self {
        case let .exists(target), let .notExists(target), let .visible(target),
             let .enabled(target), let .focused(target), let .selected(target): [target]
        case let .valueEquals(check): [check.target]
        case let .textContains(check): [check.target]
        case let .all(conditions), let .any(conditions): conditions.flatMap(\.targets)
        case let .not(condition): condition.targets
        default: []
        }
    }
}
