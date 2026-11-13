import Foundation

/// Files produced by one evidence capture. Paths are as written (absolute or artifact-relative).
nonisolated public struct EvidencePaths: Codable, Sendable {
    public var screenshot: String?
    public var annotatedScreenshot: String?
    public var annotations: String?
    public var accessibilityTree: String?
    public var bounds: Rect?
    /// Capture problems are reported instead of failing the command that asked for evidence.
    public var errors: [ArgusError]?
}
