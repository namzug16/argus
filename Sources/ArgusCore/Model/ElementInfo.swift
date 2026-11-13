import ApplicationServices
import Foundation

/// One element as observed in a single snapshot. `snapshotId` is only valid inside that snapshot.
nonisolated public struct ElementInfo: Codable, Sendable {
    public var snapshotId: String
    public var parentId: String?
    public var role: String?
    public var subrole: String?
    public var identifier: String?
    public var title: String?
    public var description: String?
    public var value: String?
    public var placeholder: String?
    public var enabled: Bool?
    public var focused: Bool?
    public var selected: Bool?
    public var bounds: Rect?
    public var actions: [String]?
    public var window: String?
    public var readError: String?
    public var selectorCandidates: [SelectorCandidate]?
    public var children: [ElementInfo]?

    func field(_ name: Selector.Field) -> String? {
        switch name {
        case .role: role
        case .subrole: subrole
        case .identifier: identifier
        case .title: title
        case .description: description
        case .value: value
        case .placeholder: placeholder
        }
    }
}
