import Foundation

/// One action in prepare, steps, cleanup, or a recovery rule. Encoded as a single-key object.
nonisolated public enum Step: Decodable, Sendable {
    case launchApp(LaunchApp)
    case closeApp(CloseApp)
    case focusApp
    case click(Click)
    case doubleClick(Click)
    case menuClick(MenuClick)
    case typeText(TypeText)
    case clearText(TargetReference)
    case pressKey(PressKey)
    case scroll(Scroll)
    case drag(Drag)
    case waitFor(TimedCondition)
    case assert(TimedCondition)
    case wait(Wait)
    case removePath(PathReference)

    public enum Strategy: String, Decodable, Sendable {
        case ax, mouse, keys, setValue
    }

    public struct LaunchApp: Decodable, Sendable {
        public var waitReadyMs: Int?
    }

    public struct CloseApp: Decodable, Sendable {
        public var timeoutMs: Int?
        public var force: Bool?
    }

    public struct Click: Decodable, Sendable {
        public var target: Target
        public var strategy: Strategy?
        public var timeoutMs: Int?
    }

    public struct MenuClick: Decodable, Sendable {
        public var path: [String]
        public var timeoutMs: Int?
    }

    public struct TypeText: Decodable, Sendable {
        public var target: Target
        public var text: String
        public var strategy: Strategy?
        public var sensitive: Bool?
        public var timeoutMs: Int?
    }

    public struct PressKey: Decodable, Sendable {
        public var keys: String
    }

    public struct Scroll: Decodable, Sendable {
        public var target: Target
        public var direction: Direction
        public var amount: Int?
        public var strategy: Strategy
        public var timeoutMs: Int?

        public enum Direction: String, Decodable, Sendable {
            case up, down, left, right
        }
    }

    public struct Drag: Decodable, Sendable {
        public var from: Target
        public var to: Target
        public var strategy: Strategy
        public var timeoutMs: Int?
    }

    public struct Wait: Decodable, Sendable {
        public var ms: Int
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        let key = try container.variantKey()
        func value<T: Decodable>(_: T.Type = T.self) throws -> T { try container.decode(T.self, forKey: key) }
        self = switch key.stringValue {
        case "launchApp": .launchApp(try value())
        case "closeApp": .closeApp(try value())
        case "focusApp": .focusApp
        case "click": .click(try value())
        case "doubleClick": .doubleClick(try value())
        case "menuClick": .menuClick(try value())
        case "typeText": .typeText(try value())
        case "clearText": .clearText(try value())
        case "pressKey": .pressKey(try value())
        case "scroll": .scroll(try value())
        case "drag": .drag(try value())
        case "waitFor": .waitFor(try value())
        case "assert": .assert(try value())
        case "wait": .wait(try value())
        case "removePath": .removePath(try value())
        default:
            throw DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: "Unknown action '\(key.stringValue)'")
        }
    }

    public var action: String {
        switch self {
        case .launchApp: "launchApp"
        case .closeApp: "closeApp"
        case .focusApp: "focusApp"
        case .click: "click"
        case .doubleClick: "doubleClick"
        case .menuClick: "menuClick"
        case .typeText: "typeText"
        case .clearText: "clearText"
        case .pressKey: "pressKey"
        case .scroll: "scroll"
        case .drag: "drag"
        case .waitFor: "waitFor"
        case .assert: "assert"
        case .wait: "wait"
        case .removePath: "removePath"
        }
    }

    /// Every target referenced, including inside conditions (for semantic validation).
    public var targets: [Target] {
        switch self {
        case let .click(click), let .doubleClick(click): [click.target]
        case let .typeText(typing): [typing.target]
        case let .clearText(reference): [reference.target]
        case let .scroll(scroll): [scroll.target]
        case let .drag(drag): [drag.from, drag.to]
        case let .waitFor(timed), let .assert(timed): timed.condition.targets
        default: []
        }
    }
}
