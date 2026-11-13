import ArgumentParser
import ArgusCore
import Foundation

struct TreeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "tree", abstract: "Export the Accessibility hierarchy as nested JSON.")

    @OptionGroup var output: OutputOptions
    @OptionGroup var target: AppTargetOptions
    @Option(help: "Maximum depth below the root.")
    var depth: Int?
    @Flag(help: "Include the menu bar.")
    var menuBar = false
    @Option(help: "Write the tree to this file; stdout then carries only a summary with the path.")
    var out: String?

    func run() async throws {
        let (target, depth, menuBar, out) = (target, depth, menuBar, out)
        try await execute(output) {
            let scope = try target.resolve()
            let snapshot = Inspector.snapshot(root: scope.window ?? scope.app, maxDepth: depth ?? .max, includeMenuBar: menuBar)
            let tree = Inspector.nest(snapshot.elements)
            var result = TreeResult(app: scope.info, elementCount: snapshot.elements.count, truncated: snapshot.truncated)
            if let out {
                let url = URL(filePath: out).standardizedFileURL
                try JSONFiles.write(tree, to: url)
                result.path = url.path
            } else {
                result.tree = tree
            }
            return (result, .success)
        }
    }
}
