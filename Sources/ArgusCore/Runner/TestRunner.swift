import Foundation

/// Executes one loaded test serially inside this process: prepare → steps → expect → cleanup.
public final class TestRunner {
    let test: LoadedTest
    let settings: TestSettings
    let artifactsDirectory: URL?
    let app: AppController
    let engine: SelectorEngine
    let wakeup = Wakeup()
    let clock = ContinuousClock()
    let started: ContinuousClock.Instant
    let testDeadline: ContinuousClock.Instant
    let testTimeoutMs: Int
    /// Destructive steps (removePath, closeApp) report what they would do instead of doing it.
    let dryRun: Bool

    /// Invariants, recovery rules, and unknown-dialog checks run while this is true
    /// (off during recovery actions and cleanup).
    var monitoring = true
    var currentPhase: StepPhase = .prepare
    var currentIndex = 0
    var recoveries: [RecoveryEvent] = []
    var ruleAttempts: [String: Int] = [:]

    public init(test: LoadedTest, artifactsDirectory: URL?, timeoutCapMs: Int? = nil, dryRun: Bool = false) {
        self.test = test
        self.dryRun = dryRun
        settings = test.definition.settings ?? TestSettings()
        self.artifactsDirectory = artifactsDirectory
        app = AppController(spec: test.definition.app, test: test)
        engine = SelectorEngine(registry: test.registry)
        started = clock.now
        testTimeoutMs = min(settings.testTimeout, timeoutCapMs ?? .max)
        testDeadline = started + .milliseconds(testTimeoutMs)
    }

    public func run(prepareOnly: Bool = false) async -> TestReport {
        let definition = test.definition
        if let artifactsDirectory { Log.mirror(to: artifactsDirectory.appending(path: "logs/runner.log")) }
        defer {
            wakeup.stop()
            Log.mirror(to: nil)
        }
        Log.info("test '\(definition.name)' (\(test.file.lastPathComponent))")
        var report = TestReport(
            test: definition.name, file: test.file.path, status: .passed,
            startedAt: Date.now.formatted(.iso8601), durationMs: 0, recovered: false,
            artifactsDirectory: artifactsDirectory?.path)
        var failure: StepFailure?

        do {
            try Permissions.requireAccessibility()
        } catch {
            failure = StepFailure(status: .error, error: ArgusError.wrap(error))
        }

        var prepareResults: [StepResult] = []
        if failure == nil {
            do {
                try await runSteps(definition.prepare ?? [], phase: .prepare, base: "$.prepare", into: &prepareResults)
            } catch let stepFailure as StepFailure {
                // Anything that stops preparation blocks the test, except the global deadline.
                let status: TestStatus = stepFailure.error.code == .timeout && clock.now >= testDeadline ? .timedOut : .blocked
                failure = StepFailure(status: status, error: stepFailure.error)
            } catch {
                failure = StepFailure(status: .error, error: ArgusError.wrap(error))
            }
        }
        report.prepare = prepareResults

        if !prepareOnly {
            var stepResults: [StepResult] = []
            if failure == nil {
                do {
                    try await runSteps(definition.steps, phase: .steps, base: "$.steps", into: &stepResults)
                } catch {
                    failure = Self.asFailure(error)
                }
            }
            report.steps = stepResults

            if failure == nil {
                let (expectResult, expectFailure) = await runExpect()
                report.expect = expectResult
                failure = expectFailure
            }
        }

        report.recoveries = recoveries.isEmpty ? nil : recoveries
        report.recovered = !recoveries.isEmpty
        if let failure {
            report.status = failure.status
            report.error = failure.error
        } else if report.recovered, definition.strictRecovery == true {
            report.status = .failed
            report.error = ArgusError(.strictRecovery, "strictRecovery is set and \(recoveries.count) recovery event(s) occurred")
        }

        if report.status != .passed {
            report.artifacts = await captureFailureEvidence()
        }

        if !prepareOnly, let cleanup = definition.cleanup, !cleanup.isEmpty {
            monitoring = false
            var cleanupResults: [StepResult] = []
            // Cleanup failures are recorded but never replace the test's own outcome.
            try? await runSteps(cleanup, phase: .cleanup, base: "$.cleanup", into: &cleanupResults, stopOnFailure: false)
            report.cleanup = cleanupResults
        }

        report.durationMs = elapsedMs(since: started)
        Log.info("test '\(definition.name)' \(report.status.rawValue) in \(report.durationMs) ms")
        if let artifactsDirectory {
            do {
                try JSONFiles.write(report, to: artifactsDirectory.appending(path: "report.json"))
            } catch {
                Log.info("could not write report.json: \(ArgusError.wrap(error).message)")
            }
        }
        return report
    }

    /// Runs steps in order, appending a result for each; throws the first failure.
    func runSteps(
        _ steps: [Step], phase: StepPhase, base: String, into results: inout [StepResult], stopOnFailure: Bool = true
    ) async throws {
        for (index, step) in steps.enumerated() {
            if phase != .recovery {
                currentPhase = phase
                currentIndex = index
            }
            let path = JSONPath.key(JSONPath.index(base, index), step.action)
            let (result, failure) = await perform(step, phase: phase, index: index, jsonPath: path)
            results.append(result)
            if let failure, stopOnFailure { throw failure }
        }
    }

    func runExpect() async -> (StepResult?, StepFailure?) {
        currentPhase = .expect
        currentIndex = 0
        guard let expect = test.definition.expect else {
            // No expectation: still surface invariant violations or unknown dialogs left by the last step.
            do {
                try await checkInterruptions()
                return (nil, nil)
            } catch {
                return (nil, Self.asFailure(error))
            }
        }
        let start = clock.now
        var result = StepResult(
            index: 0, phase: .expect, action: "expect", status: .passed, startedAtMs: elapsedMs(since: started),
            durationMs: 0, jsonPath: "$.expect", detail: expect.condition.label)
        var failure: StepFailure?
        do {
            try await waitFor(expect, defaultTimeoutMs: settings.assertionTimeout)
        } catch {
            failure = Self.asFailure(error)
            result.status = failure?.stepStatus ?? .error
            result.error = failure?.error
        }
        result.durationMs = elapsedMs(since: start)
        return (result, failure)
    }

    func elapsedMs(since instant: ContinuousClock.Instant) -> Int {
        let duration = clock.now - instant
        return Int(duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000)
    }

    static func asFailure(_ error: any Error) -> StepFailure {
        if let failure = error as? StepFailure { return failure }
        let error = ArgusError.wrap(error)
        return StepFailure(status: error.code == .timeout ? .timedOut : .error, error: error)
    }

    /// Screenshot, overlay, and AX dump for the failure point, per `onFailure` (all on by default).
    func captureFailureEvidence() async -> EvidencePaths? {
        guard let artifactsDirectory else { return nil }
        let options = test.definition.onFailure
        let wantsScreenshot = options?.screenshot ?? true
        let wantsTree = options?.accessibilityTree ?? true
        guard wantsScreenshot || wantsTree else { return nil }
        let index = String(currentIndex)
        let name = "\(currentPhase.rawValue)-\(String(repeating: "0", count: max(0, 3 - index.count)))\(index)"
        let base = artifactsDirectory.appending(path: "failures/\(name)")
        var paths = EvidencePaths()
        // Only the app's own window is captured; never the whole screen, which may show unrelated content.
        if wantsScreenshot, let window = app.focusedWindow {
            do {
                (paths, _) = try await Evidence.capture(
                    .window(window), pid: app.pid, base: base, annotate: options?.annotateScreenshot ?? true, tree: wantsTree)
            } catch {
                paths.errors = [ArgusError.wrap(error)]
            }
        }
        if wantsTree, paths.accessibilityTree == nil, let pid = app.pid {
            let url = base.appendingPathExtension("ax.json")
            do {
                try Evidence.writeTree(pid: pid, to: url)
                paths.accessibilityTree = url.path
            } catch {
                paths.errors = (paths.errors ?? []) + [ArgusError.wrap(error)]
            }
        }
        return paths.relative(to: artifactsDirectory)
    }
}
