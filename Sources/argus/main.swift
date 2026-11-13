import AppKit
import ArgumentParser
import ArgusCore
import Foundation

struct Argus: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "argus",
        abstract: "Agent-first macOS end-to-end testing: inspect native UI through Accessibility and run JSON-defined tests.",
        discussion: """
        Workflow (every command prints one JSON object on stdout; logs go to stderr):
          argus doctor                                 check permissions and session
          argus apps                                   list running apps
          argus inspect --app <name|bundleId>          actionable elements + selector candidates
          argus tree --app <app> --out tree.json       full accessibility hierarchy
          argus screenshot --app <app> --annotate      PNG + numbered overlay + annotations JSON
          argus schema --kind test                     JSON Schema for tests (also: registry, report)
          argus validate <file.test.json>              schema + semantic checks, no GUI actions
          argus prepare <file.test.json>               run only the prepare phase
          argus run <file.test.json|dir> --artifacts <dir>

        Files: tests are *.test.json, element registries are *.elements.json. Paths inside
        a file resolve relative to that file.

        Exit codes: 0 success/passed, 1 test failed, 2 invalid arguments or configuration,
        3 blocked (preparation, missing app/fixture), 4 runtime/automation error
        (including missing permissions), 5 timeout.
        """,
        version: "0.1.0",
        subcommands: [
            DoctorCommand.self, AppsCommand.self, InspectCommand.self, TreeCommand.self, ScreenshotCommand.self,
            SchemaCommand.self, ValidateCommand.self, PrepareCommand.self, RunCommand.self,
        ])
}

// ScreenCaptureKit and CGEvent posting require an initialized CoreGraphics connection.
_ = await MainActor.run { NSApplication.shared }

func runAsync(_ command: inout some AsyncParsableCommand) async throws {
    try await command.run()
}

// Parse errors must honor the documented exit code (2) and the single-JSON-object stdout contract.
do {
    var command = try Argus.parseAsRoot()
    if var asyncCommand = command as? any AsyncParsableCommand {
        try await runAsync(&asyncCommand)
    } else {
        try command.run()
    }
} catch let exit as ExitCode {
    Argus.exit(withError: exit)
} catch {
    if Argus.exitCode(for: error) == .success || error is CleanExit {
        Argus.exit(withError: error)
    }
    let message = Argus.message(for: error)
    let wantsText = CommandLine.arguments.contains("text")
    Output.emitError(ArgusError(.invalidArguments, message, hint: "Run `argus --help`"), format: wantsText ? .text : .json)
    Argus.exit(withError: ExitCode(ArgusExitCode.invalidInput))
}
