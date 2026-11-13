import Foundation

/// Exact-match AX property selector. Every present field must equal the element's value.
nonisolated public struct Selector: Codable, Equatable, Sendable {
    public enum Field: String, CaseIterable, Sendable {
        case role, subrole, identifier, title, description, value, placeholder
    }

    public var role: String?
    public var subrole: String?
    public var identifier: String?
    public var title: String?
    public var description: String?
    public var value: String?
    public var placeholder: String?
    /// Ancestor scope; resolved first and required to be unique.
    public var within: Target?

    public init(
        role: String? = nil, subrole: String? = nil, identifier: String? = nil, title: String? = nil,
        description: String? = nil, value: String? = nil, placeholder: String? = nil, within: Target? = nil
    ) {
        self.role = role
        self.subrole = subrole
        self.identifier = identifier
        self.title = title
        self.description = description
        self.value = value
        self.placeholder = placeholder
        self.within = within
    }

    public func expected(_ field: Field) -> String? {
        switch field {
        case .role: role
        case .subrole: subrole
        case .identifier: identifier
        case .title: title
        case .description: description
        case .value: value
        case .placeholder: placeholder
        }
    }

    mutating func setExpected(_ field: Field, _ value: String) {
        switch field {
        case .role: role = value
        case .subrole: subrole = value
        case .identifier: identifier = value
        case .title: title = value
        case .description: description = value
        case .value: self.value = value
        case .placeholder: placeholder = value
        }
    }

    /// Role is listed first so the cheapest, most selective attribute rejects most nodes.
    var constraints: [(Field, String)] {
        Field.allCases.compactMap { field in expected(field).map { (field, $0) } }
    }

    func matches(_ read: (Field) -> String?) -> Bool {
        constraints.allSatisfy { field, expected in read(field) == expected }
    }

    func matchesIgnoringScope(_ element: ElementInfo) -> Bool {
        matches { element.field($0) }
    }

    @MainActor func matches(_ node: AXNode) -> Bool {
        matches { node.field($0) }
    }
}
