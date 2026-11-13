import ApplicationServices
import Foundation

/// Live selector resolution. Always re-queries AX; never caches elements between calls.
public struct SelectorEngine {
    public var registry: [String: Selector]
    public var maxVisitedNodes = 20000

    public init(registry: [String: Selector] = [:]) {
        self.registry = registry
    }

    public func selector(for target: Target) throws -> Selector {
        switch target {
        case let .inline(selector): return selector
        case let .registry(name):
            guard let selector = registry[name] else {
                throw ArgusError(.invalidConfiguration, "Unknown registry element '\(name)'", selector: name)
            }
            return selector
        }
    }

    /// All current matches for `target` under `root` (the app element). Throws only for
    /// configuration errors or an ambiguous `within` scope; zero matches is an empty array.
    public func resolveAll(_ target: Target, root: AXNode, depth: Int = 0) throws -> [AXNode] {
        guard depth < 16 else {
            throw ArgusError(.invalidConfiguration, "Selector scope nesting is too deep (cycle?)", selector: target.label)
        }
        let selector = try selector(for: target)
        var scope = root
        if let within = selector.within {
            let scopes = try resolveAll(within, root: root, depth: depth + 1)
            if scopes.isEmpty { return [] }
            guard scopes.count == 1 else {
                throw ArgusError(
                    .ambiguousSelector, "Scope '\(within.label)' matched \(scopes.count) elements",
                    selector: within.label, candidates: Self.describe(scopes))
            }
            scope = scopes[0]
        }
        return search(selector, under: scope, includeScope: depth == 0 && selector.within == nil)
    }

    /// Exactly one match, or a typed error carrying candidate evidence.
    public func resolveUnique(_ target: Target, root: AXNode) throws -> AXNode? {
        let matches = try resolveAll(target, root: root)
        guard matches.count <= 1 else {
            throw ArgusError(
                .ambiguousSelector, "Selector '\(target.label)' matched \(matches.count) elements; it must match exactly one",
                selector: target.label,
                hint: "Add an identifier, or scope it with \"within\"",
                candidates: Self.describe(matches))
        }
        return matches.first
    }

    private func search(_ selector: Selector, under scope: AXNode, includeScope: Bool) -> [AXNode] {
        let includeMenus = selector.role?.hasPrefix("AXMenu") ?? false
        var matches: [AXNode] = []
        var visited = 0
        var stack = includeScope ? [scope] : scope.children.reversed()
        while let node = stack.popLast(), visited < maxVisitedNodes {
            visited += 1
            let role = node.role
            if role == "AXMenuBar", !includeMenus { continue }
            if selector.matches(node) { matches.append(node) }
            stack.append(contentsOf: node.children.reversed())
        }
        return matches
    }

    static func describe(_ nodes: [AXNode]) -> [ElementInfo] {
        nodes.prefix(10).enumerated().map { index, node in
            ElementInfo(
                snapshotId: "candidate-\(index)", role: node.role, subrole: node.subrole, identifier: node.identifier,
                title: node.title, description: node.descriptionText, value: node.value, enabled: node.enabled,
                bounds: node.frame, window: node.window?.title)
        }
    }
}
