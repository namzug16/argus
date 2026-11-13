import Foundation

nonisolated public enum JSONFiles {
    public static func encode(_ value: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(value)
    }

    public static func write(_ value: some Encodable, to url: URL) throws {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encode(value).write(to: url, options: .atomic)
        } catch {
            throw ArgusError(.ioError, "Cannot write \(url.path): \(error.localizedDescription)",
                             hint: "Choose a writable location with --out or --artifacts.")
        }
    }
}
