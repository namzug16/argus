import Foundation
import Testing
@testable import ArgusCore

struct ReportSchemaTests {
    static let step = StepResult(
        index: 1, phase: .steps, action: "waitFor", status: .failed, startedAtMs: 10, durationMs: 5000,
        target: "dialog.new", jsonPath: "$.steps[1].waitFor", timing: ["readinessMs": 3],
        error: ArgusError(.elementNotFound, "not found", selector: "dialog.new", candidates: [
            ElementInfo(snapshotId: "candidate-0", role: "AXButton", bounds: Rect(CGRect(x: 1.5, y: 2, width: 3, height: 4))),
        ]))

    static let report = TestReport(
        test: "demo", file: "/tmp/demo.test.json", status: .failed, startedAt: "2026-01-01T00:00:00Z", durationMs: 5100,
        recovered: true,
        recoveries: [RecoveryEvent(ruleId: "focus", trigger: "appFocused(false)", phase: .steps, stepIndex: 1,
                                   attempt: 1, atMs: 20, outcome: .resumed, actions: [step])],
        prepare: [], steps: [step], expect: step, cleanup: [],
        error: ArgusError(.elementNotFound, "not found"),
        artifacts: EvidencePaths(screenshot: "failures/steps-001.png", bounds: Rect(CGRect(x: 0, y: 0, width: 10, height: 10))),
        artifactsDirectory: "/tmp/artifacts")

    func validate(_ value: some Encodable) throws -> [Diagnostic] {
        let json = try JSONDecoder().decode(JSONValue.self, from: JSONFiles.encode(value))
        return ShapeValidator.validate(json, against: Schemas.report)
    }

    @Test func testReportMatchesPublishedSchema() throws {
        #expect(try validate(Self.report).isEmpty)
    }

    @Test func suiteReportMatchesPublishedSchema() throws {
        let suite = SuiteReport(suite: "tests/", tests: [Self.report], durationMs: 5200, artifactsDirectory: "/tmp/a")
        #expect(try validate(suite).isEmpty)
        #expect(suite.status == .failed)
        #expect(suite.counts == ["failed": 1])
    }

    @Test func worstStatusPrecedence() {
        #expect(TestStatus.worst([.passed, .failed, .blocked]) == .blocked)
        #expect(TestStatus.worst([.timedOut, .error, .failed]) == .error)
        #expect(TestStatus.worst([.failed, .timedOut]) == .timedOut)
        #expect(TestStatus.worst([]) == .passed)
    }
}
