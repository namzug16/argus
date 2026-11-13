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

extension EvidencePaths {
    /// Report paths relative to the artifacts directory, so the folder can be moved or archived.
    func relative(to directory: URL) -> EvidencePaths {
        let prefix = directory.standardizedFileURL.path + "/"
        func strip(_ path: String?) -> String? {
            path.map { $0.hasPrefix(prefix) ? String($0.dropFirst(prefix.count)) : $0 }
        }
        var copy = self
        copy.screenshot = strip(screenshot)
        copy.annotatedScreenshot = strip(annotatedScreenshot)
        copy.annotations = strip(annotations)
        copy.accessibilityTree = strip(accessibilityTree)
        return copy
    }
}
