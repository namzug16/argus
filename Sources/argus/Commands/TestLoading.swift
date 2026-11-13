import ArgusCore
import Foundation

/// Load every test up front; any invalid file aborts the whole invocation with exit code 2.
enum TestLoading {
    static func loadAll(_ files: [URL]) -> (tests: [LoadedTest], invalid: ValidateResult?) {
        var tests: [LoadedTest] = []
        var results: [ValidatedFile] = []
        var diagnostics: [Diagnostic] = []
        for file in files {
            let (test, problems) = TestLoader.load(file)
            results.append(ValidatedFile(file: file.path, kind: "test", valid: problems.isEmpty, name: test?.definition.name))
            diagnostics += problems
            if let test { tests.append(test) }
        }
        return diagnostics.isEmpty ? (tests, nil) : ([], ValidateResult(valid: false, files: results, diagnostics: diagnostics))
    }

    static func defaultArtifactsDirectory() -> URL {
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)
            .timeSeparator(.omitted).dateSeparator(.omitted))
        return URL(filePath: "artifacts/run-\(stamp)").standardizedFileURL
    }
}
