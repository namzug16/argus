import Foundation

nonisolated public enum PathResolver {
    /// Absolute, standardized path with symlinks resolved on the deepest existing ancestor,
    /// so containment checks cannot be escaped through `..` or symlinks.
    public static func canonical(_ path: String, relativeTo directory: URL) -> URL {
        let expanded = (path as NSString).expandingTildeInPath
        let url = expanded.hasPrefix("/") ? URL(filePath: expanded) : directory.appending(path: expanded)
        var existing = url.standardizedFileURL
        var remainder: [String] = []
        while !FileManager.default.fileExists(atPath: existing.path), existing.path != "/" {
            remainder.insert(existing.lastPathComponent, at: 0)
            existing.deleteLastPathComponent()
        }
        var resolved = existing.resolvingSymlinksInPath()
        for component in remainder { resolved.append(path: component) }
        return resolved.standardizedFileURL
    }

    public static func isInside(_ url: URL, _ root: URL) -> Bool {
        let rootComponents = root.standardizedFileURL.pathComponents
        let components = url.standardizedFileURL.pathComponents
        return components.count > rootComponents.count && Array(components.prefix(rootComponents.count)) == rootComponents
    }
}
