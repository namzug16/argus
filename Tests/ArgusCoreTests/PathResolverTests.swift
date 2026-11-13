import Foundation
import Testing
@testable import ArgusCore

struct PathResolverTests {
    @Test func resolvesRelativeToDirectoryAndCollapsesDotDot() throws {
        let files = try TestFiles()
        let resolved = PathResolver.canonical("out/../out/a.txt", relativeTo: files.directory)
        let root = PathResolver.canonical("out", relativeTo: files.directory)
        #expect(PathResolver.isInside(resolved, root))
        #expect(!PathResolver.isInside(PathResolver.canonical("out/../b.txt", relativeTo: files.directory), root))
        #expect(!PathResolver.isInside(root, root))
    }

    @Test func symlinkEscapeIsDetected() throws {
        let files = try TestFiles()
        let owned = files.directory.appending(path: "owned")
        try FileManager.default.createDirectory(at: owned, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: owned.appending(path: "link"), withDestinationURL: URL(filePath: "/tmp"))
        let target = PathResolver.canonical("owned/link/victim", relativeTo: files.directory)
        #expect(!PathResolver.isInside(target, PathResolver.canonical("owned", relativeTo: files.directory)))
    }
}
