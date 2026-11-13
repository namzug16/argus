import Foundation

nonisolated public enum TestDiscovery {
    public static let testSuffix = ".test.json"
    public static let registrySuffix = ".elements.json"

    /// Expand files/directories into files matching `suffixes`, sorted for deterministic order.
    /// Explicitly named files are kept regardless of suffix.
    public static func expand(_ paths: [String], suffixes: [String]) throws -> [URL] {
        var files: [URL] = []
        for path in paths {
            let url = URL(filePath: path).standardizedFileURL
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
                throw ArgusError(.invalidArguments, "No such file or directory: \(path)")
            }
            guard isDirectory.boolValue else {
                files.append(url)
                continue
            }
            let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)
            let found = (enumerator?.allObjects as? [URL] ?? []).filter { file in
                suffixes.contains { file.lastPathComponent.hasSuffix($0) }
            }
            guard !found.isEmpty else {
                throw ArgusError(.invalidArguments, "No \(suffixes.joined(separator: " or ")) files under \(path)")
            }
            files += found.map(\.standardizedFileURL).sorted { $0.path < $1.path }
        }
        return files
    }
}
