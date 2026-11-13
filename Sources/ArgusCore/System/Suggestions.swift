import Foundation

/// "Did you mean …?" support for typos in keys, enum values, and registry names.
nonisolated public enum Suggestions {
    public static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a.lowercased()), b = Array(b.lowercased())
        guard !a.isEmpty else { return b.count }
        guard !b.isEmpty else { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }

    /// The closest candidate within a typo-sized distance, or one the word abbreviates, if any.
    public static func closest(to word: String, in candidates: some Sequence<String>) -> String? {
        let candidates = Array(candidates)
        let threshold = max(2, word.count / 3)
        let lowered = word.lowercased()
        if lowered.count >= 3, let abbreviated = candidates.filter({ $0.lowercased().hasPrefix(lowered) }).min(by: { $0.count < $1.count }) {
            return abbreviated
        }
        return candidates
            .map { ($0, editDistance(word, $0)) }
            .filter { $0.1 <= threshold }
            .min { $0.1 < $1.1 }?.0
    }

    /// Loose text similarity for near-match ranking: case-insensitive equality, containment, or a small typo.
    static func isSimilar(_ expected: String, _ actual: String?) -> Bool {
        guard let actual, !actual.isEmpty else { return false }
        let e = expected.lowercased(), a = actual.lowercased()
        return e == a || e.contains(a) || a.contains(e) || editDistance(e, a) <= max(2, e.count / 4)
    }
}
