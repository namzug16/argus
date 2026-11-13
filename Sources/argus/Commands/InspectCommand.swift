import ArgumentParser
import ArgusCore
import Foundation

struct InspectCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "inspect",
        abstract: "List actionable elements with properties, bounds, and ranked selector candidates.",
        discussion: "snapshotId values are only valid within this output; use selectorCandidates in tests.")

    @OptionGroup var output: OutputOptions
    @OptionGroup var target: AppTargetOptions
    @Flag(help: "Include non-actionable elements (static text, groups, ...).")
    var all = false
    @Flag(help: "Include the menu bar (needed to discover menu titles for menuClick).")
    var menuBar = false
    @Option(help: "Maximum depth below the root.")
    var depth: Int?
    @Option(help: "Write the elements to this file; stdout then carries only a summary with the path.")
    var out: String?

    func run() async throws {
        let (target, all, menuBar, depth, out) = (target, all, menuBar, depth, out)
        try await execute(output) {
            let scope = try target.resolve()
            let snapshot = Inspector.snapshot(
                root: scope.window ?? scope.app, maxDepth: depth ?? .max, includeMenuBar: menuBar)
            let elements = snapshot.elements
                .filter { all || Inspector.isActionable($0) }
                .map { element in
                    var element = element
                    element.selectorCandidates = Inspector.candidates(for: element, in: snapshot.elements)
                    return element
                }
            var result = InspectResult(app: scope.info, truncated: snapshot.truncated, elementCount: elements.count)
            if let out {
                let url = URL(filePath: out).standardizedFileURL
                try JSONFiles.write(elements, to: url)
                result.path = url.path
            } else {
                result.elements = elements
            }
            return (result, .success)
        }
    }
}
