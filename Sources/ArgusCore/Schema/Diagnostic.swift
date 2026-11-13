import Foundation

/// One validation problem, located by file and JSON path (e.g. `$.steps[3].click.target`).
nonisolated public struct Diagnostic: Codable, Sendable {
    public var code: String
    public var message: String
    public var file: String?
    public var jsonPath: String
    /// The concrete fix: a did-you-mean, the allowed values, or an example.
    public var hint: String?
}
