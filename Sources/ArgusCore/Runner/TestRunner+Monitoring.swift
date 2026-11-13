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
                    .timeout, "Test exceeded its \(testTimeoutMs) ms deadline (settings.testTimeoutMs or --timeout)"))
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
                    .invariantViolated, "Invariant \(invariant.label) violated: \(observation.detail ?? "condition false")",
                    condition: invariant.label, jsonPath: JSONPath.index("$.invariants", index)))
            }
        }
        if try await applyRecoveryRule() { return }
        guard let root = app.root, let dialog = DialogDetector.unknownDialogs(root: root, registry: test.registry).first else {
            return
        }
        throw StepFailure(status: .failed, error: ArgusError(
            .unknownDialog, "Unknown dialog appeared: \(DialogDetector.describe(dialog))",
            hint: "Never dismissed automatically. If it is expected, add it to the registry and handle it with a recovery rule.",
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
                throw StepFailure(status: .failed, error: ArgusError(
                    .recoveryExhausted,
                    "Recovery rule '\(rule.id)' triggered again (\(rule.when.label)) but its attempts or maxRecoveries (\(maxRecoveries)) are used up",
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
        var lastDetail: String?
        try await poll(until: deadline(afterMs: timeoutMs + stableForMs), onTimeout: {
            let code: ErrorCode = switch condition {
            case .exists: .elementNotFound
            case .fileExists, .directoryExists: .fileNotFound
            default: .conditionNotMet
            }
            return StepFailure(status: .failed, error: ArgusError(
                code, "\(condition.label) was not met within \(timeoutMs) ms: \(lastDetail ?? "condition false")",
                selector: condition.targets.first?.label, condition: condition.label))
        }) { () -> Void? in
            let observation = try evaluator.evaluate(condition)
            guard observation.satisfied else {
                satisfiedSince = nil
                lastDetail = observation.detail
                return nil
            }
            let since = satisfiedSince ?? clock.now
            satisfiedSince = since
            if stableForMs > 0, clock.now - since < .milliseconds(stableForMs) {
                lastDetail = "held for less than stableForMs (\(stableForMs) ms)"
                return nil
            }
            return ()
        }
    }
}
