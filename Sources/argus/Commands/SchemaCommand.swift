import ArgumentParser
import ArgusCore
import Foundation

struct SchemaCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "schema", abstract: "Print the JSON Schema for tests, element registries, or reports.")

    @OptionGroup var output: OutputOptions
    @Option(help: "Which document: test, registry, or report.")
    var kind: String = "test"
    @Option(help: "Schema version (only \"1\" exists).")
    var schemaVersion: String = "1"

    func run() async throws {
        let (kind, schemaVersion) = (kind, schemaVersion)
        try await execute(output) {
            guard schemaVersion == "1" else {
                throw ArgusError(.invalidArguments, "Unknown schema version '\(schemaVersion)'; available: 1")
            }
            guard let document = Schemas.document(kind: kind) else {
                throw ArgusError(.invalidArguments, "Unknown kind '\(kind)'; available: \(Schemas.kinds.joined(separator: ", "))")
            }
            return (SchemaEmitter.emit(document), .success)
        }
    }
}
