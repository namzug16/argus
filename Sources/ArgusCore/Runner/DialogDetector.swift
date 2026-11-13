import ApplicationServices
import Foundation

/// Finds dialogs and sheets in the app under test that no registry element describes.
/// A dialog is known when a registry selector matches it directly, or when a registry selector
/// with an app-authored `identifier` matches something inside it (SwiftUI sheets and alerts
/// expose no identifying attributes of their own). Generic selectors like `{"title": "OK"}`
/// therefore never make an arbitrary alert "known".
enum DialogDetector {
    static let dialogSubroles: Set<String> = ["AXDialog", "AXSystemDialog", "AXFloatingWindow"]

    static func unknownDialogs(root: AXNode, registry: [String: Selector]) -> [AXNode] {
        var dialogs: [AXNode] = []
        for window in root.windows {
            if let subrole = window.subrole, dialogSubroles.contains(subrole) { dialogs.append(window) }
            dialogs += window.children.filter { $0.role == "AXSheet" }
        }
        let identified = registry.values.filter { $0.identifier != nil }
        return dialogs.filter { dialog in
            !registry.values.contains { $0.matches(dialog) } && !contains(dialog, anyOf: identified)
        }
    }

    private static func contains(_ dialog: AXNode, anyOf selectors: [Selector], limit: Int = 500) -> Bool {
        guard !selectors.isEmpty else { return false }
        var stack = dialog.children
        var visited = 0
        while let node = stack.popLast(), visited < limit {
            visited += 1
            if selectors.contains(where: { $0.matches(node) }) { return true }
            stack += node.children
        }
        return false
    }

    /// Visible text inside a dialog (message, button labels), so the error says what it is about.
    static func texts(in dialog: AXNode, limit: Int = 6) -> [String] {
        var texts: [String] = []
        var stack = Array(dialog.children.reversed())
        var visited = 0
        while let node = stack.popLast(), visited < 300, texts.count < limit {
            visited += 1
            let text = node.role == "AXStaticText" ? (node.value ?? node.title) : node.role == "AXButton" ? (node.title ?? node.descriptionText) : nil
            if let text, !text.isEmpty, !texts.contains(text) { texts.append(text) }
            stack += node.children.reversed()
        }
        return texts
    }

    static func describe(_ node: AXNode) -> String {
        let kind = node.role == "AXSheet" ? "sheet" : "dialog window (\(node.subrole ?? "no subrole"))"
        let name = node.title ?? node.descriptionText ?? node.identifier
        return name.map { "\(kind) '\($0)'" } ?? kind
    }
}
