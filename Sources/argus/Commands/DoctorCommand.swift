import ArgumentParser
import ArgusCore
import Foundation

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
