import ApplicationServices
import Foundation

public enum Inspector {
    static let nonActionableActions: Set<String> = ["AXShowMenu", "AXScrollToVisible", "AXShowDefaultUI", "AXShowAlternateUI"]
    static let editableRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField", "AXSecureTextField"]

    /// Pre-order walk. The menu bar is skipped unless requested: it is large and rarely what a selector targets.
    public static func snapshot(root: AXNode, maxDepth: Int = .max, includeMenuBar: Bool = false, maxElements: Int = 5000) -> Snapshot {
        var snapshot = Snapshot(elements: [], nodes: [], truncated: false)
        func visit(_ node: AXNode, parentId: String?, depth: Int, window: String?) {
            guard snapshot.elements.count < maxElements else { snapshot.truncated = true; return }
            let roleRead = node.raw(kAXRoleAttribute)
            let role = roleRead.value as? String
            if role == "AXMenuBar", !includeMenuBar, depth > 0 { return }
            let id = "e-\(snapshot.elements.count)"
            let window = role == "AXWindow" ? (node.title ?? window) : window
            let actions = node.actions
            snapshot.elements.append(ElementInfo(
                snapshotId: id, parentId: parentId, role: role, subrole: node.subrole,
                identifier: node.identifier, title: node.title, description: node.descriptionText,
                value: node.value, placeholder: node.placeholder, enabled: node.enabled, focused: node.focused,
                selected: node.selected, bounds: node.frame, actions: actions.isEmpty ? nil : actions, window: window,
                readError: roleRead.error == .success ? nil : "AXError \(roleRead.error.rawValue) reading AXRole"))
            snapshot.nodes.append(node)
            guard depth < maxDepth else { return }
            for child in node.children {
                visit(child, parentId: id, depth: depth + 1, window: window)
            }
        }
        visit(root, parentId: nil, depth: 0, window: root.role == "AXWindow" ? root.title : nil)
        return snapshot
    }

    public static func isActionable(_ element: ElementInfo) -> Bool {
        if let role = element.role, editableRoles.contains(role) { return true }
        return (element.actions ?? []).contains { !nonActionableActions.contains($0) }
    }

    /// Durable selectors first: identifier, then labels, then window-scoped fallbacks. Values are never proposed.
    public static func candidates(for element: ElementInfo, in elements: [ElementInfo]) -> [SelectorCandidate] {
        guard let role = element.role else { return [] }
        var proposals: [(Selector, String)] = []
        if let identifier = element.identifier { proposals.append((Selector(role: role, identifier: identifier), "high")) }
        if let title = element.title { proposals.append((Selector(role: role, title: title), "medium")) }
        if let description = element.description { proposals.append((Selector(role: role, description: description), "medium")) }
        if let placeholder = element.placeholder { proposals.append((Selector(role: role, placeholder: placeholder), "medium")) }
        var candidates = proposals.map { selector, stability in
            let count = elements.count { selector.matchesIgnoringScope($0) }
            return SelectorCandidate(selector: selector, unique: count == 1, matchCount: count, stability: stability)
        }
        if !candidates.contains(where: \.unique), var first = candidates.first, let window = element.window, role != "AXWindow" {
            let windowSelector = Selector(role: "AXWindow", title: window)
            first.selector.within = .inline(windowSelector)
            let count = elements.count { candidate in
                first.selector.matchesIgnoringScope(candidate) && candidate.window == window
            }
            first.unique = count == 1
            first.matchCount = count
            first.stability = "low"
            candidates.append(first)
        }
        return candidates
    }

    /// Rebuild the parent/child hierarchy from a flat pre-order list.
    public static func nest(_ elements: [ElementInfo]) -> [ElementInfo] {
        var childrenByParent: [String: [ElementInfo]] = [:]
        for element in elements.reversed() {
            var element = element
            element.children = childrenByParent.removeValue(forKey: element.snapshotId)
            childrenByParent[element.parentId ?? "", default: []].insert(element, at: 0)
        }
        return childrenByParent[""] ?? []
    }
}
