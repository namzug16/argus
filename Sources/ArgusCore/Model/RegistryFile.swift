import Foundation

/// A parsed `*.elements.json` file: logical names mapped to selectors.
nonisolated public struct RegistryFile: Decodable, Sendable {
    public var schemaVersion: String
    public var elements: [String: Selector]
}
