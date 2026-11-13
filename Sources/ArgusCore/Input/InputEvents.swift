import CoreGraphics
import Foundation

/// Synthetic keyboard/mouse input via CGEvent. Coordinates are global, top-left origin (same as AX).
public enum InputEvents {
    static let source = CGEventSource(stateID: .hidSystemState)

    public static func typeText(_ text: String) async throws {
        for character in text {
            let units = Array(String(character).utf16)
            guard let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                  let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            else { throw Self.eventFailure("keyboard") }
            for event in [down, up] {
                event.flags = []
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                event.post(tap: .cghidEventTap)
            }
            // Apps drop keystrokes delivered faster than their event loop drains them.
            try await Task.sleep(for: .milliseconds(8))
        }
    }

    public static func press(_ combo: KeyCombo) throws {
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: combo.keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: combo.keyCode, keyDown: false)
        else { throw Self.eventFailure("keyboard") }
        down.flags = combo.flags
        up.flags = combo.flags
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    public static func click(at point: CGPoint, count: Int = 1) throws {
        try mouse(.mouseMoved, at: point)
        for clickState in 1...count {
            try mouse(.leftMouseDown, at: point, clickState: clickState)
            try mouse(.leftMouseUp, at: point, clickState: clickState)
        }
    }

    public static func scroll(at point: CGPoint, direction: Step.Scroll.Direction, lines: Int) throws {
        try mouse(.mouseMoved, at: point)
        let (vertical, horizontal): (Int32, Int32) = switch direction {
        case .up: (Int32(lines), 0)
        case .down: (-Int32(lines), 0)
        case .left: (0, Int32(lines))
        case .right: (0, -Int32(lines))
        }
        guard let event = CGEvent(scrollWheelEvent2Source: source, units: .line, wheelCount: 2,
                                  wheel1: vertical, wheel2: horizontal, wheel3: 0)
        else { throw Self.eventFailure("scroll") }
        event.location = point
        event.post(tap: .cghidEventTap)
    }

    public static func drag(from start: CGPoint, to end: CGPoint) async throws {
        try mouse(.mouseMoved, at: start)
        try mouse(.leftMouseDown, at: start)
        let steps = 12
        for step in 1...steps {
            let progress = Double(step) / Double(steps)
            let point = CGPoint(x: start.x + (end.x - start.x) * progress, y: start.y + (end.y - start.y) * progress)
            try mouse(.leftMouseDragged, at: point)
            try await Task.sleep(for: .milliseconds(15))
        }
        try mouse(.leftMouseUp, at: end)
    }

    private static func eventFailure(_ kind: String) -> ArgusError {
        ArgusError(.axActionFailed, "macOS refused to create a synthetic \(kind) event",
                   hint: "Input events need a logged-in, unlocked GUI session and Accessibility permission; run `argus doctor`.")
    }

    private static func mouse(_ type: CGEventType, at point: CGPoint, clickState: Int = 1) throws {
        guard let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
        else { throw Self.eventFailure("mouse") }
        event.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
        event.post(tap: .cghidEventTap)
    }
}
