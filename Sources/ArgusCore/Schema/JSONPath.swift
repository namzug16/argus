import Foundation

nonisolated enum JSONPath {
    static func key(_ base: String, _ key: String) -> String {
        let isIdentifier = key.first.map { $0.isLetter || $0 == "_" } == true
            && key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
        return isIdentifier ? "\(base).\(key)" : "\(base)[\"\(key)\"]"
    }

    static func index(_ base: String, _ index: Int) -> String { "\(base)[\(index)]" }
}
