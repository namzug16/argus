import Foundation

/// Maps an overlay label in an annotated screenshot back to AX properties.
nonisolated public struct Annotation: Codable, Sendable {
    public var label: Int
    public var element: ElementInfo
}
