import ArgumentParser
import ArgusCore
import Foundation

struct RunCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "run",
        abstract: "Run one test file, or every *.test.json under a directory, serially.",
        discussion: """
        Writes report.json (and failures/, logs/) under --artifacts; a suite gets one subdirectory per test.
        Exit code: 0 all passed; otherwise the most serious status (error 4 > timed_out 5 > blocked 3 > failed 1).
        """)

    @OptionGroup var output: OutputOptions
    @Argument(help: "Test files or directories.")
    var paths: [String]
    @Option(help: "Artifacts directory (default: artifacts/run-<timestamp>).")
    var artifacts: String?
    @Option(name: .customLong("timeout"), help: "Cap each test's total duration, in milliseconds.")
    var timeoutMs: Int?

    func run() async throws {
        let (paths, artifacts, timeoutMs, format) = (paths, artifacts, timeoutMs, output.format)
        let isSuite = paths.count > 1 || paths.contains { path in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
        }
        try await execute(output) { () -> (AnyEncodable, ArgusExitCode) in
            let files = try TestDiscovery.expand(paths, suffixes: [TestDiscovery.testSuffix])
            let (tests, invalid) = TestLoading.loadAll(files)
            if let invalid { return (AnyEncodable(invalid, format: format), .invalidInput) }
            let root = artifacts.map { URL(filePath: $0).standardizedFileURL } ?? TestLoading.defaultArtifactsDirectory()
            if !isSuite, let test = tests.first {
                let report = await TestRunner(test: test, artifactsDirectory: root, timeoutCapMs: timeoutMs).run()
                return (AnyEncodable(report, format: format), report.status.exitCode)
            }
            let started = ContinuousClock.now
            var reports: [TestReport] = []
            for test in tests {
                let directory = root.appending(path: test.file.lastPathComponent.replacing(TestDiscovery.testSuffix, with: ""))
                reports.append(await TestRunner(test: test, artifactsDirectory: directory, timeoutCapMs: timeoutMs).run())
            }
            let elapsed = ContinuousClock.now - started
            let suite = SuiteReport(
                suite: paths.joined(separator: " "), tests: reports,
                durationMs: Int(elapsed.components.seconds * 1000 + elapsed.components.attoseconds / 1_000_000_000_000_000),
                artifactsDirectory: root.path)
            try JSONFiles.write(suite, to: root.appending(path: "report.json"))
            return (AnyEncodable(suite, format: format), suite.status.exitCode)
        }
    }
}
