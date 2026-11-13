import Foundation

/// Explains selector failures with live evidence an agent can act on.
extension SelectorEngine {
    /// Why `target` matched nothing: a scope that is itself missing, or the closest live elements.
    public func diagnoseMissing(_ target: Target, root: AXNode) -> (message: String?, nearMatches: [NearMatch]) {
        guard let selector = try? selector(for: target) else { return (nil, []) }
        var scope = root
        if let within = selector.within {
            let scopes = (try? resolveAll(within, root: root)) ?? []
            guard scopes.count == 1 else {
                let missing = diagnoseMissing(within, root: root)
                return ("its scope '\(within.label)' matched \(scopes.count) elements", missing.nearMatches)
            }
            scope = scopes[0]
        }
        let snapshot = Inspector.snapshot(root: scope, includeMenuBar: selector.role?.hasPrefix("AXMenu") ?? false)
        let ranked = snapshot.elements.compactMap { element -> (NearMatch, Int)? in
            var score = 0
            var nonRoleMatches = 0
            var similar = false
            var differences: [String: String] = [:]
            for (field, expected) in selector.constraints {
                let actual = element.field(field)
                if actual == expected {
                    score += 2
                    if field != .role { nonRoleMatches += 1 }
                } else {
                    differences[field.rawValue] = actual ?? "<none>"
                    if Suggestions.isSimilar(expected, actual) {
                        score += 1
                        similar = true
                    }
                }
            }
            // A shared role alone is noise (every button); require a matching or similar label/identifier.
            guard differences.count <= 2, nonRoleMatches > 0 || similar else { return nil }
            var element = element
            element.selectorCandidates = Inspector.candidates(for: element, in: snapshot.elements).filter(\.unique)
            element.children = nil
            return (NearMatch(element: element, differences: differences), score)
        }
        let nearMatches = ranked.sorted { $0.1 > $1.1 }.prefix(5).map(\.0)
        return (nil, Array(nearMatches))
    }

    /// Candidates for an ambiguous selector, each with a field that would single it out.
    static func describeAmbiguous(_ nodes: [AXNode], selector: Selector) -> [ElementInfo] {
        var described = describe(nodes)
        let fields: [Selector.Field] = [.identifier, .title, .description, .placeholder, .value]
        for index in described.indices {
            for field in fields where selector.expected(field) == nil {
                guard let value = described[index].field(field),
                      described.count(where: { $0.field(field) == value }) == 1
                else { continue }
                var refined = selector
                refined.setExpected(field, value)
                let stability = field == .identifier ? "high" : field == .value ? "low" : "medium"
                described[index].selectorCandidates = [
                    SelectorCandidate(selector: refined, unique: true, matchCount: 1, stability: stability),
                ]
                break
            }
        }
        return described
    }
}
