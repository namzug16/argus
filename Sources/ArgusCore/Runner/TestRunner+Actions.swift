import ApplicationServices
import Foundation

extension TestRunner {
    func perform(_ step: Step, phase: StepPhase, index: Int, jsonPath: String) async -> (StepResult, StepFailure?) {
        let start = clock.now
        var result = StepResult(
            index: index, phase: phase, action: step.action, status: .passed,
            startedAtMs: elapsedMs(since: started), durationMs: 0, jsonPath: jsonPath)
        var failure: StepFailure?
        do {
            let outcome = try await dispatch(step)
            result.target = outcome.target
            result.changed = outcome.changed
            result.detail = outcome.detail
            var timing: [String: Int] = [:]
            timing["readinessMs"] = outcome.readinessMs
            timing["dispatchMs"] = outcome.dispatchMs
            result.timing = timing.isEmpty ? nil : timing
        } catch {
            var stepFailure = Self.asFailure(error)
            stepFailure.error.jsonPath = stepFailure.error.jsonPath ?? jsonPath
            failure = stepFailure
            result.status = stepFailure.stepStatus
            result.error = stepFailure.error
            result.target = result.target ?? step.targets.first?.label
        }
        result.durationMs = elapsedMs(since: start)
        Log.info("\(phase.rawValue)[\(index)] \(step.action) \(result.status.rawValue) (\(result.durationMs) ms)"
            + (result.error.map { " \($0.code.rawValue): \($0.message)" } ?? ""))
        return (result, failure)
    }

    func dispatch(_ step: Step) async throws -> StepOutcome {
        switch step {
        case let .launchApp(launch):
            return try await launchApp(waitReadyMs: launch.waitReadyMs ?? 60_000)
        case let .closeApp(close):
            return try await closeApp(force: close.force ?? false, timeoutMs: close.timeoutMs ?? settings.actionTimeout)
        case .focusApp:
            return try await focusApp()
        case let .click(click):
            let mouse = click.strategy == .mouse
            return try await interact(click.target, timeoutMs: click.timeoutMs, frontmost: mouse, mouse: mouse) { node in
                if mouse {
                    try InputEvents.click(at: try center(of: node, click.target))
                } else {
                    try press(node, click.target)
                }
                return nil
            }
        case let .doubleClick(click):
            return try await interact(click.target, timeoutMs: click.timeoutMs, frontmost: true, mouse: true) { node in
                try InputEvents.click(at: try center(of: node, click.target), count: 2)
                return nil
            }
        case let .menuClick(menu):
            return try await menuClick(menu.path, timeoutMs: menu.timeoutMs ?? settings.actionTimeout)
        case let .typeText(typing):
            let setValue = typing.strategy == .setValue
            let shown = typing.sensitive == true ? "\(typing.text.count) characters (masked)" : "\"\(typing.text)\""
            return try await interact(typing.target, timeoutMs: typing.timeoutMs, frontmost: !setValue, mouse: false) { node in
                if setValue {
                    let error = node.set(kAXValueAttribute, typing.text as CFString)
                    guard error == .success else {
                        let settable = node.isAttributeSettable(kAXValueAttribute)
                        throw ArgusError(.axActionFailed, "Setting AXValue on '\(typing.target.label)' failed: \(error.explanation)"
                                            + (settable ? "" : "; its AXValue is not settable"),
                                         selector: typing.target.label,
                                         hint: "Remove \"strategy\": \"setValue\" to type real keystrokes instead.")
                    }
                } else {
                    try await focus(node, typing.target)
                    try await InputEvents.typeText(typing.text)
                }
                return "typed \(shown)"
            }
        case let .clearText(reference):
            return try await interact(reference.target, timeoutMs: reference.timeoutMs, frontmost: true, mouse: false) { node in
                try await focus(node, reference.target)
                try InputEvents.press(KeyCombo.parse("cmd+a"))
                try InputEvents.press(KeyCombo.parse("delete"))
                return nil
            }
        case let .pressKey(press):
            let combo = try KeyCombo.parse(press.keys)
            let readiness = clock.now
            try await poll(until: deadline(afterMs: settings.actionTimeout), onTimeout: {
                ReadinessIssue.appNotFocused.failure(app.label, timeoutMs: settings.actionTimeout)
            }) { app.isFrontmost ? () : nil }
            let dispatchStart = clock.now
            try InputEvents.press(combo)
            return StepOutcome(detail: press.keys, readinessMs: elapsedMs(since: readiness), dispatchMs: elapsedMs(since: dispatchStart))
        case let .scroll(scroll):
            return try await interact(scroll.target, timeoutMs: scroll.timeoutMs, frontmost: true, mouse: true) { node in
                try InputEvents.scroll(at: try center(of: node, scroll.target), direction: scroll.direction, lines: scroll.amount ?? 3)
                return "\(scroll.direction.rawValue) \(scroll.amount ?? 3) lines"
            }
        case let .drag(drag):
            var destination = CGPoint.zero
            _ = try await interact(drag.to, timeoutMs: drag.timeoutMs, frontmost: true, mouse: true) { node in
                destination = try center(of: node, drag.to)
                return nil
            }
            var outcome = try await interact(drag.from, timeoutMs: drag.timeoutMs, frontmost: true, mouse: true) { node in
                try await InputEvents.drag(from: try center(of: node, drag.from), to: destination)
                return nil
            }
            outcome.target = "\(drag.from.label) → \(drag.to.label)"
            return outcome
        case let .waitFor(timed):
            try await waitFor(timed, defaultTimeoutMs: settings.assertionTimeout)
            return StepOutcome(target: timed.condition.targets.first?.label, detail: timed.condition.label)
        case let .assert(timed):
            try await waitFor(timed, defaultTimeoutMs: 0)
            return StepOutcome(target: timed.condition.targets.first?.label, detail: timed.condition.label)
        case let .wait(wait):
            let end = deadline(afterMs: wait.ms)
            try await poll(until: end, onTimeout: { StepFailure(status: .error, error: ArgusError(.internalError, "The wait step overran its own deadline")) }) {
                clock.now >= end ? () : nil
            }
            return StepOutcome(detail: "\(wait.ms) ms")
        case let .removePath(reference):
            return try removePath(reference.path)
        }
    }

    /// Wait for a uniquely resolved, actionable target, then run `action` on it.
    func interact(
        _ target: Target, timeoutMs: Int?, frontmost: Bool, mouse: Bool,
        _ action: (AXNode) async throws -> String?
    ) async throws -> StepOutcome {
        let timeoutMs = timeoutMs ?? settings.actionTimeout
        let readinessStart = clock.now
        var issue = ReadinessIssue.notFound
        var lastFrame: Rect?
        var frameSince = clock.now
        let node = try await poll(until: deadline(afterMs: timeoutMs), onTimeout: {
            let diagnosis = issue == .notFound ? app.root.map { engine.diagnoseMissing(target, root: $0) } : nil
            return issue.failure(target.label, timeoutMs: timeoutMs, diagnosis: diagnosis)
        }) { () -> AXNode? in
            guard let root = app.root else { issue = .appNotRunning; return nil }
            guard let node = try engine.resolveUnique(target, root: root) else { issue = .notFound; return nil }
            if node.enabled == false { issue = .disabled; return nil }
            // Undeterminable visibility (nil) does not block: AX cannot prove it either way.
            if Visibility.isVisible(node) == false { issue = .notVisible; return nil }
            if frontmost, !app.isFrontmost { issue = .appNotFocused; return nil }
            if mouse {
                guard let frame = node.frame, !frame.isEmpty else { issue = .noBounds; return nil }
                if frame != lastFrame {
                    lastFrame = frame
                    frameSince = clock.now
                }
                if clock.now - frameSince < .milliseconds(settings.stableFor) { issue = .moving; return nil }
            }
            return node
        }
        let readinessMs = elapsedMs(since: readinessStart)
        let dispatchStart = clock.now
        let detail = try await action(node)
        return StepOutcome(target: target.label, detail: detail, readinessMs: readinessMs, dispatchMs: elapsedMs(since: dispatchStart))
    }

    func press(_ node: AXNode, _ target: Target) throws {
        guard node.actions.contains(kAXPressAction) else {
            let actions = node.actions.isEmpty ? "none" : node.actions.joined(separator: ", ")
            throw ArgusError(.actionUnsupported, "'\(target.label)' (\(node.role ?? "unknown role")) does not support AXPress; its AX actions are: \(actions)",
                             selector: target.label,
                             hint: "Add \"strategy\": \"mouse\" to click its center, or target the actual control (often a parent or child; `argus inspect --all` shows the hierarchy).")
        }
        let error = node.perform(kAXPressAction)
        guard error == .success else {
            throw ArgusError(.axActionFailed, "AXPress on '\(target.label)' failed: \(error.explanation)", selector: target.label,
                             hint: error == .invalidUIElement
                                ? "The UI changed between lookup and press; add a waitFor for the state that should precede this click."
                                : ErrorCode.axActionFailed.defaultHint)
        }
    }

    func center(of node: AXNode, _ target: Target) throws -> CGPoint {
        guard let frame = node.frame, !frame.isEmpty else {
            throw ArgusError(.elementNotReady, "'\(target.label)' has no on-screen frame, which a mouse action needs", selector: target.label,
                             hint: "Use the default AX strategy, or make the element visible first.")
        }
        return frame.center
    }

    /// Give keyboard focus to a text input and confirm it took before typing.
    func focus(_ node: AXNode, _ target: Target) async throws {
        node.set(kAXFocusedAttribute, kCFBooleanTrue)
        try await poll(until: deadline(afterMs: 2000), onTimeout: {
            StepFailure(status: .timedOut, error: ArgusError(
                .elementNotReady, "'\(target.label)' did not accept keyboard focus", selector: target.label,
                hint: "Click it first, or use \"strategy\": \"setValue\""))
        }) { () -> Void? in
            if node.focused == true { return () }
            if let focused = app.root?.node(kAXFocusedUIElementAttribute), focused.isSame(as: node) { return () }
            return nil
        }
    }

    func launchApp(waitReadyMs: Int) async throws -> StepOutcome {
        let wasRunning = app.running != nil
        if !wasRunning { try await app.launch() }
        let start = clock.now
        try await poll(until: deadline(afterMs: waitReadyMs), onTimeout: {
            StepFailure(status: .timedOut, error: ArgusError(
                .timeout, "\(app.label) did not become ready (running, answering AX, with a window) within \(waitReadyMs) ms"))
        }) { app.isReady ? () : nil }
        return StepOutcome(target: app.label, changed: !wasRunning, readinessMs: elapsedMs(since: start))
    }

    func closeApp(force: Bool, timeoutMs: Int) async throws -> StepOutcome {
        guard app.running != nil else { return StepOutcome(target: app.label, changed: false) }
        if dryRun { return StepOutcome(target: app.label, changed: false, detail: "dry run: would quit \(app.label)") }
        app.terminate(force: force)
        try await poll(until: deadline(afterMs: timeoutMs), onTimeout: {
            StepFailure(status: .timedOut, error: ArgusError(
                .timeout, "\(app.label) did not quit within \(timeoutMs) ms",
                hint: force ? nil : "It may be showing a save prompt; handle it, or pass \"force\": true"))
        }) { app.running == nil ? () : nil }
        return StepOutcome(target: app.label, changed: true)
    }

    func focusApp() async throws -> StepOutcome {
        guard app.running != nil else {
            throw StepFailure(status: .error, error: ArgusError(.appNotFound, "\(app.label) is not running", hint: "Add a launchApp step first"))
        }
        if app.isFrontmost { return StepOutcome(target: app.label, changed: false) }
        app.activate()
        let timeoutMs = settings.actionTimeout
        try await poll(until: deadline(afterMs: timeoutMs), onTimeout: {
            ReadinessIssue.appNotFocused.failure(app.label, timeoutMs: timeoutMs)
        }) { app.isFrontmost ? () : nil }
        return StepOutcome(target: app.label, changed: true)
    }

    /// Walk AXMenuBar → AXMenuBarItem → AXMenu → AXMenuItem by exact titles and press the final item.
    func menuClick(_ path: [String], timeoutMs: Int) async throws -> StepOutcome {
        var missing = (level: 0, available: [String]())
        var disabled = false
        let item = try await poll(until: deadline(afterMs: timeoutMs), onTimeout: {
            if disabled {
                return StepFailure(status: .timedOut, error: ArgusError(
                    .elementNotReady, "Menu item '\(path.joined(separator: " > "))' exists but stayed disabled for \(timeoutMs) ms",
                    selector: path.joined(separator: " > "),
                    hint: "The app disables this command in its current state (e.g. nothing selected, no window focused). Add the step that enables it first."))
            }
            let title = path[missing.level]
            return StepFailure(status: .timedOut, error: ArgusError(
                .elementNotFound, "Menu item '\(title)' not found at level \(missing.level) of '\(path.joined(separator: " > "))'",
                selector: path.joined(separator: " > "),
                hint: missing.available.isEmpty
                    ? "No menu items are exposed at that level; the app may build this menu lazily. Check titles with `argus inspect --menu-bar`."
                    : Suggestions.closest(to: title, in: missing.available).map { "Did you mean '\($0)'? Available: \(missing.available.joined(separator: ", "))" }
                        ?? "Titles must match exactly (including … and capitalization). Available: \(missing.available.joined(separator: ", "))",
                actual: missing.available.joined(separator: ", ")))
        }) { () -> AXNode? in
            guard let menuBar = app.root?.node(kAXMenuBarAttribute) else { return nil }
            var container = menuBar
            for (level, title) in path.enumerated() {
                let items = level == 0
                    ? container.children
                    : container.children.first { $0.role == "AXMenu" }?.children ?? []
                guard let match = items.first(where: { $0.title == title }) else {
                    missing = (level, items.compactMap(\.title))
                    return nil
                }
                container = match
            }
            disabled = container.enabled == false
            return disabled ? nil : container
        }
        let dispatchStart = clock.now
        let error = item.perform(kAXPressAction)
        guard error == .success else {
            throw ArgusError(.axActionFailed, "AXPress on menu item '\(path.joined(separator: " > "))' failed: \(error.explanation)",
                             selector: path.joined(separator: " > "),
                             hint: "Try the equivalent keyboard shortcut with pressKey, or check the item is enabled with `argus inspect --menu-bar`.")
        }
        return StepOutcome(target: path.joined(separator: " > "), dispatchMs: elapsedMs(since: dispatchStart))
    }

    /// Deletes a test-owned path. Containment is re-checked at run time against canonical paths.
    func removePath(_ path: String) throws -> StepOutcome {
        let url = test.resolve(path)
        let roots = test.ownedRoots.filter { !SemanticValidator.isTooBroad($0) }
        guard roots.contains(where: { PathResolver.isInside(url, $0) }) else {
            throw StepFailure(status: .error, error: ArgusError(.pathNotAllowed, "removePath refused \(url.path): it is not inside any allowed ownedPaths entry"))
        }
        guard FileManager.default.fileExists(atPath: url.path) else { return StepOutcome(target: url.path, changed: false) }
        if dryRun { return StepOutcome(target: url.path, changed: false, detail: "dry run: would remove \(url.path)") }
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            throw StepFailure(status: .error, error: ArgusError(.ioError, "Cannot remove \(url.path): \(error.localizedDescription)",
                                                               hint: "Check permissions on the path and that no process holds it open."))
        }
        return StepOutcome(target: url.path, changed: true)
    }
}
