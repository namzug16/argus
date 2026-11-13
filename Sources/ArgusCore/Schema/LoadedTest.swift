import Foundation

/// A validated test with its registry, ready to run.
nonisolated public struct LoadedTest: Sendable {
    public var definition: TestDefinition
    public var file: URL
    public var registry: [String: Selector]
    public var registryFile: URL?

    public var directory: URL { file.deletingLastPathComponent() }

    public func resolve(_ path: String) -> URL {
        PathResolver.canonical(path, relativeTo: directory)
    }

    public var ownedRoots: [URL] { (definition.ownedPaths ?? []).map(resolve) }
}
