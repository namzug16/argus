import ArgumentParser
import ArgusCore
import Foundation

struct Argus: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "argus",
        abstract: "Agent-first macOS end-to-end testing: inspect native UI through Accessibility and run JSON-defined tests.",
        version: "0.1.0",
        subcommands: [
            DoctorCommand.self, AppsCommand.self,
        ])
}

struct DoctorCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "doctor", abstract: "Check OS version, permissions, and GUI session readiness.")

    @OptionGroup var output: OutputOptions
    @Flag(help: "Trigger the system prompts for missing Accessibility/Screen Recording permissions.")
    var requestPermissions = false

    func run() async throws {
        let requestPermissions = requestPermissions
        try await execute(output) {
            let result = Doctor.run(requestPermissions: requestPermissions)
            return (result, result.ok ? .success : .runtimeError)
        }
    }
}

struct AppsResult: Encodable {
    var schemaVersion = "1"
    var apps: [AppInfo]
}

struct AppsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "apps", abstract: "List running applications with bundle ID, pid, and accessibility status.")

    @OptionGroup var output: OutputOptions

    func run() async throws {
        try await execute(output) {
            let apps = Apps.regularApps()
                .filter { $0.activationPolicy == .regular }
                .map { Apps.info($0, probeAccessibility: true) }
            return (AppsResult(apps: apps), .success)
        }
    }
}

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
