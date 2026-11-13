import Foundation

/// Writes throwaway test/registry files into a fresh temporary directory.
struct TestFiles {
    let directory: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory.appending(path: "argus-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    @discardableResult
    func write(_ name: String, _ contents: String) throws -> URL {
        let url = directory.appending(path: name)
        try Data(contents.utf8).write(to: url)
        return url
    }

    static let registry = """
    { "schemaVersion": "1", "elements": {
      "window.main": { "role": "AXWindow", "title": "Main" },
      "button.save": { "role": "AXButton", "identifier": "save", "within": "window.main" }
    } }
    """
}
