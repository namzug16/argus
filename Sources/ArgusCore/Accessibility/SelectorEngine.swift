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
                throw ArgusError(.invalidConfiguration, "Unknown registry element '\(name)'", selector: name,
                                 hint: Suggestions.closest(to: name, in: registry.keys).map { "Did you mean '\($0)'?" }
                                     ?? "Define it under \"elements\" in the registry file, or use an inline selector object.")
            }
            return selector
        }
    }

    /// All current matches for `target` under `root` (the app element). Throws only for
    /// configuration errors or an ambiguous `within` scope; zero matches is an empty array.
    public func resolveAll(_ target: Target, root: AXNode, depth: Int = 0) throws -> [AXNode] {
        guard depth < 16 else {
            throw ArgusError(.invalidConfiguration, "Selector scope nesting is deeper than 16 levels", selector: target.label,
                             hint: "Check the \"within\" chain for a cycle; `argus validate` reports registry cycles.")
        }
        let selector = try selector(for: target)
        var scope = root
        if let within = selector.within {
            let scopes = try resolveAll(within, root: root, depth: depth + 1)
            if scopes.isEmpty { return [] }
            guard scopes.count == 1 else {
                throw ArgusError(
                    .ambiguousSelector, "Scope '\(within.label)' of '\(target.label)' matched \(scopes.count) elements; a scope must match exactly one",
                    selector: within.label,
                    hint: "Make the \"within\" selector unique using one of the candidates' selectorCandidates.",
                    candidates: Self.describeAmbiguous(scopes, selector: (try? self.selector(for: within)) ?? Selector()))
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
                hint: "Replace the selector with one of the candidates' selectorCandidates (each matches exactly one element), "
                    + "or scope it with \"within\". If several identical elements are expected, give them distinct identifiers in the app.",
                candidates: Self.describeAmbiguous(matches, selector: (try? selector(for: target)) ?? Selector()))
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
