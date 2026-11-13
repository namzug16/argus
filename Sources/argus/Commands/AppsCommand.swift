import ArgumentParser
import ArgusCore
import Foundation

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
