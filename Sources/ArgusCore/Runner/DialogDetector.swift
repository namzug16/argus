import ApplicationServices
import Foundation

/// Finds dialogs and sheets in the app under test that no registry element describes.
enum DialogDetector {
    static let dialogSubroles: Set<String> = ["AXDialog", "AXSystemDialog", "AXFloatingWindow"]

    static func unknownDialogs(root: AXNode, registry: [String: Selector]) -> [AXNode] {
        var dialogs: [AXNode] = []
        for window in root.windows {
            if let subrole = window.subrole, dialogSubroles.contains(subrole) { dialogs.append(window) }
            dialogs += window.children.filter { $0.role == "AXSheet" }
        }
        return dialogs.filter { dialog in !registry.values.contains { $0.matches(dialog) } }
    }

    static func describe(_ node: AXNode) -> String {
        let name = node.title ?? node.descriptionText ?? node.identifier ?? "untitled"
        return "\(node.role ?? "?")/\(node.subrole ?? "-") '\(name)'"
    }
}
