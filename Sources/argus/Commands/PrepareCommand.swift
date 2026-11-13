import ArgumentParser
import ArgusCore
import Foundation

struct PrepareCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "prepare",
        abstract: "Run only a test's prepare phase and report what was checked, what changed, and readiness.")

    @OptionGroup var output: OutputOptions
    @Argument(help: "Test file.")
    var path: String
    @Option(help: "Artifacts directory for logs and failure evidence (default: none).")
    var artifacts: String?
    @Option(name: .customLong("timeout"), help: "Cap the preparation's total duration, in milliseconds.")
    var timeoutMs: Int?
    @Flag(help: "Report what removePath/closeApp would change without changing anything.")
    var dryRun = false

    func run() async throws {
        let (path, artifacts, timeoutMs, dryRun, format) = (path, artifacts, timeoutMs, dryRun, output.format)
        try await execute(output) { () -> (AnyEncodable, ArgusExitCode) in
            let (tests, invalid) = TestLoading.loadAll([URL(filePath: path).standardizedFileURL])
            if let invalid { return (AnyEncodable(invalid, format: format), .invalidInput) }
            let directory = artifacts.map { URL(filePath: $0).standardizedFileURL }
            let runner = TestRunner(test: tests[0], artifactsDirectory: directory, timeoutCapMs: timeoutMs, dryRun: dryRun)
            let report = await runner.run(prepareOnly: true)
            return (AnyEncodable(report, format: format), report.status.exitCode)
        }
    }
}
