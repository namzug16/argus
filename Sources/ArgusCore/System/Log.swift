import Foundation

/// Progress/diagnostic logging. Always stderr (never stdout, which carries the single JSON result),
/// optionally mirrored into a run's logs/runner.log.
public enum Log {
    public static var quiet = false
    static var fileHandle: FileHandle?

    public static func info(_ message: String) {
        let line = "[argus] \(message)\n"
        if !quiet { FileHandle.standardError.write(Data(line.utf8)) }
        fileHandle?.write(Data((ISO8601DateFormatter().string(from: Date()) + " " + line).utf8))
    }

    static func mirror(to url: URL?) {
        try? fileHandle?.close()
        fileHandle = nil
        guard let url else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: url.path, contents: nil)
        fileHandle = try? FileHandle(forWritingTo: url)
    }
}
