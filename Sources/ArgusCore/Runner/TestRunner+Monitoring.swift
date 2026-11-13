import Foundation

extension TestRunner {
    var evaluator: ConditionEvaluator { ConditionEvaluator(engine: engine, app: app, test: test) }

    /// Repeatedly runs `probe` until it returns a value. Every iteration first enforces the test
    /// deadline and (while monitoring) invariants, recovery rules, and unknown-dialog detection.
    func poll<Value>(
        until deadline: ContinuousClock.Instant,
        onTimeout: () -> StepFailure,
        _ probe: () throws -> Value?
    ) async throws -> Value {
        while true {
            if clock.now >= testDeadline {
                throw StepFailure(status: .timedOut, error: ArgusError(
                    .timeout, "Test exceeded its \(testTimeoutMs) ms deadline during \(currentPhase.rawValue)[\(currentIndex)]",
                    hint: "Raise settings.testTimeoutMs (or the --timeout cap), or check the report timings for the step that is unexpectedly slow."))
            }
            try await checkInterruptions()
            if let value = try probe() { return value }
            let now = clock.now
            if now >= deadline { throw onTimeout() }
            wakeup.observe(pid: app.pid)
            let remaining = min(deadline, testDeadline) - now
            await wakeup.wait(upTo: min(.milliseconds(settings.pollInterval), remaining))
        }
    }

    func deadline(afterMs milliseconds: Int) -> ContinuousClock.Instant {
        min(clock.now + .milliseconds(milliseconds), testDeadline)
    }

    func checkInterruptions() async throws {
        guard monitoring else { return }
        let evaluator = evaluator
        for (index, invariant) in (test.definition.invariants ?? []).enumerated() {
            let observation = try evaluator.evaluate(invariant)
            guard observation.satisfied else {
                throw StepFailure(status: .failed, error: ArgusError(
                    .invariantViolated,
                    "Invariant \(invariant.label) stopped holding during \(currentPhase.rawValue)[\(currentIndex)]: \(observation.detail ?? "condition false")",
                    condition: invariant.label, jsonPath: JSONPath.index("$.invariants", index),
                    expected: observation.expected, actual: observation.actual))
            }
        }
        if try await applyRecoveryRule() { return }
        guard let root = app.root, let dialog = DialogDetector.unknownDialogs(root: root, registry: test.registry).first else {
            return
        }
        let texts = DialogDetector.texts(in: dialog)
        let quoted = texts.isEmpty ? "" : " saying \(texts.map { "\"\($0)\"" }.joined(separator: " / "))"
        throw StepFailure(status: .failed, error: ArgusError(
            .unknownDialog,
            "An unexpected \(DialogDetector.describe(dialog))\(quoted) appeared during \(currentPhase.rawValue)[\(currentIndex)]; argus left it untouched and stopped",
            actual: texts.joined(separator: " / "),
            candidates: SelectorEngine.describe([dialog])))
    }

    /// Runs the first recovery rule whose trigger holds. Returns true when it ran and the
    /// interrupted step should re-check readiness. Rule actions are never monitored themselves.
    func applyRecoveryRule() async throws -> Bool {
        let rules = test.definition.recovery?.rules ?? []
        guard !rules.isEmpty else { return false }
        let evaluator = evaluator
        for (ruleIndex, rule) in rules.enumerated() {
            guard try evaluator.evaluate(rule.when).satisfied else { continue }
            let attempt = ruleAttempts[rule.id, default: 0] + 1
            let maxRecoveries = test.definition.recovery?.maxRecoveries ?? 3
            guard attempt <= (rule.maxAttempts ?? 1), recoveries.count < maxRecoveries else {
                let limit = attempt > (rule.maxAttempts ?? 1)
                    ? "its maxAttempts (\(rule.maxAttempts ?? 1)) is used up"
                    : "recovery.maxRecoveries (\(maxRecoveries)) is used up"
                throw StepFailure(status: .failed, error: ArgusError(
                    .recoveryExhausted,
                    "Recovery rule '\(rule.id)' triggered again (\(rule.when.label)) but \(limit)",
                    condition: rule.when.label, jsonPath: JSONPath.index("$.recovery.rules", ruleIndex)))
            }
            ruleAttempts[rule.id] = attempt
            Log.info("recovery '\(rule.id)' triggered by \(rule.when.label) (attempt \(attempt))")
            let interrupted = (phase: currentPhase, index: currentIndex)
            var event = RecoveryEvent(
                ruleId: rule.id, trigger: rule.when.label, phase: interrupted.phase, stepIndex: interrupted.index,
                attempt: attempt, atMs: elapsedMs(since: started), outcome: .resumed, actions: [])
            monitoring = false
            defer { monitoring = true }
            do {
                try await runSteps(rule.actions, phase: .recovery,
                                   base: "\(JSONPath.index("$.recovery.rules", ruleIndex)).actions", into: &event.actions)
            } catch {
                event.outcome = .failed
                recoveries.append(event)
                throw StepFailure(status: .failed, error: ArgusError(
                    .recoveryFailed, "Recovery rule '\(rule.id)' failed: \(Self.asFailure(error).error.message)",
                    jsonPath: JSONPath.index("$.recovery.rules", ruleIndex)))
            }
            if rule.resume == .fail {
                event.outcome = .failed
                recoveries.append(event)
                throw StepFailure(status: .failed, error: ArgusError(
                    .recoveryFailed, "Recovery rule '\(rule.id)' ran and is configured to fail the test (resume: fail)",
                    condition: rule.when.label, jsonPath: JSONPath.index("$.recovery.rules", ruleIndex)))
            }
            recoveries.append(event)
            return true
        }
        return false
    }

    /// Waits until the condition holds continuously for `stableForMs` within the deadline.
    func waitFor(_ timed: TimedCondition, defaultTimeoutMs: Int) async throws {
        let timeoutMs = timed.timeoutMs ?? defaultTimeoutMs
        let stableForMs = timed.stableForMs ?? 0
        let condition = timed.condition
        let evaluator = evaluator
        var satisfiedSince: ContinuousClock.Instant?
        var last: Observation?
        var flickered = false
        try await poll(until: deadline(afterMs: timeoutMs + stableForMs), onTimeout: {
            conditionFailure(condition, last, timeoutMs: timeoutMs, stableForMs: stableForMs, flickered: flickered)
        }) { () -> Void? in
            let observation = try evaluator.evaluate(condition)
            guard observation.satisfied else {
                if satisfiedSince != nil { flickered = true }
                satisfiedSince = nil
                last = observation
                return nil
            }
            let since = satisfiedSince ?? clock.now
            satisfiedSince = since
            if stableForMs > 0, clock.now - since < .milliseconds(stableForMs) { return nil }
            return ()
        }
    }

    func conditionFailure(
        _ condition: Condition, _ observation: Observation?, timeoutMs: Int, stableForMs: Int, flickered: Bool
    ) -> StepFailure {
        // Held at the deadline but not yet for the whole stableForMs window.
        guard let observation else {
            return StepFailure(status: .failed, error: ArgusError(
                .conditionNotMet, "\(condition.label) held, but not continuously for stableForMs (\(stableForMs) ms) before the \(timeoutMs) ms deadline",
                condition: condition.label,
                hint: "The UI is still changing. Raise timeoutMs, or lower stableForMs if brief flicker is acceptable."))
        }
        var diagnosis: (message: String?, nearMatches: [NearMatch])?
        if let missing = observation.missingTarget, let root = app.root {
            diagnosis = engine.diagnoseMissing(missing, root: root)
        }
        let nearMatches = diagnosis.flatMap { $0.nearMatches.isEmpty ? nil : $0.nearMatches }
        let code: ErrorCode = switch condition {
        case .exists: .elementNotFound
        case .fileExists, .directoryExists: .fileNotFound
        default: .conditionNotMet
        }
        var message = "\(condition.label) was not met within \(timeoutMs) ms: \(observation.detail ?? "condition false")"
        if let scope = diagnosis?.message { message += " (\(scope))" }
        if flickered { message += "; it held briefly but did not stay true" }
        return StepFailure(status: .failed, error: ArgusError(
            code, message, selector: (observation.missingTarget ?? condition.targets.first)?.label, condition: condition.label,
            hint: conditionHint(condition, observation, hasNearMatches: nearMatches != nil),
            expected: observation.expected, actual: observation.actual, nearMatches: nearMatches))
    }

    func conditionHint(_ condition: Condition, _ observation: Observation, hasNearMatches: Bool) -> String {
        if !condition.targets.isEmpty, app.running == nil {
            return "The app under test is not running. Add {\"launchApp\": {}} to prepare, or check whether it crashed."
        }
        if let missing = observation.missingTarget {
            return hasNearMatches
                ? "No element matches '\(missing.label)'. nearMatches lists similar live elements, what differs, and selectors that match them; fix the selector or registry entry. If the element appears later, raise timeoutMs."
                : "No element matches '\(missing.label)' and nothing similar exists; the UI is probably on a different screen or state. Check the failure screenshot and the steps before this one, or run `argus inspect`."
        }
        switch condition {
        case .notExists:
            return "The element is still there. Add the step that closes or dismisses it before this point, or raise timeoutMs if it disappears slowly."
        case .valueEquals, .titleEquals, .textContains:
            return "The element exists but shows \(observation.actual ?? "something else"). If that is the correct behavior, update the expected text; if it is still changing, raise timeoutMs; otherwise the app is wrong."
        case .fileExists, .fileNotExists, .directoryExists:
            return "Relative paths resolve against \(test.directory.path) (the test file's directory). Check the resolved path above, or that the app actually wrote the file."
        case .enabled, .focused, .selected, .visible:
            return "The element exists but is not in the expected state. Add the step that changes it, or raise timeoutMs."
        default:
            return ErrorCode.conditionNotMet.defaultHint
        }
    }
}
