import ArgumentParser
import ArgusCore
import Foundation

struct ValidateCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "validate",
        abstract: "Validate test (*.test.json) and registry (*.elements.json) files. Performs no GUI actions.")

    @OptionGroup var output: OutputOptions
    @Argument(help: "Files or directories.")
    var paths: [String]

    func run() async throws {
        let paths = paths
        try await execute(output) {
            let files = try TestDiscovery.expand(paths, suffixes: [TestDiscovery.testSuffix, TestDiscovery.registrySuffix])
            var results: [ValidatedFile] = []
            var diagnostics: [Diagnostic] = []
            for file in files {
                if file.lastPathComponent.hasSuffix(TestDiscovery.registrySuffix) {
                    let (_, problems) = TestLoader.loadRegistry(file)
                    results.append(ValidatedFile(file: file.path, kind: "registry", valid: problems.isEmpty))
                    diagnostics += problems
                } else {
                    let (test, problems) = TestLoader.load(file)
                    results.append(ValidatedFile(file: file.path, kind: "test", valid: problems.isEmpty, name: test?.definition.name))
                    diagnostics += problems
                }
            }
            let valid = diagnostics.isEmpty
            return (ValidateResult(valid: valid, files: results, diagnostics: diagnostics), valid ? .success : .invalidInput)
        }
    }
}
