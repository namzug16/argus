import AppKit
import ArgumentParser
import ArgusCore
import Foundation

struct Argus: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "argus",
        abstract: "Agent-first macOS end-to-end testing: inspect native UI through Accessibility and run JSON-defined tests.",
        discussion: """
        Every command prints one JSON object on stdout; logs go to stderr.

        Workflow:
          argus doctor                    permissions and session check
          argus apps                      running apps
          argus inspect --app <app>       actionable elements + selectors
          argus tree --app <app>          full accessibility hierarchy
          argus screenshot --annotate     PNG + numbered element overlay
          argus schema --kind test        JSON Schema (test|registry|report)
          argus validate <path>           static checks, no GUI actions
          argus prepare <file>            run only the prepare phase
          argus run <file|dir>            run tests, write report.json

        Files: tests are *.test.json, registries are *.elements.json.
        Paths inside a file resolve relative to that file.

        Exit codes:
          0 passed   1 test failed   2 invalid arguments/configuration
          3 blocked  4 runtime error (incl. permissions)   5 timeout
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
    let subcommand = CommandLine.arguments.dropFirst().first { name in
        Argus.configuration.subcommands.contains { $0.configuration.commandName == name }
    }
    let help = subcommand.map { "argus \($0) --help" } ?? "argus --help"
    Output.emitError(ArgusError(.invalidArguments, message, hint: "Run `\(help)` for the exact syntax and options."),
                     format: wantsText ? .text : .json)
    Argus.exit(withError: ExitCode(ArgusExitCode.invalidInput))
}
