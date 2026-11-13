import Foundation

nonisolated enum StrictJSON {
    /// Foundation's parser accepts trailing commas (`[1,]`); strict JSON does not.
    /// Returns the 1-based line of the first trailing comma outside a string, if any.
    static func trailingCommaLine(in data: Data) -> Int? {
        var line = 1
        var inString = false
        var escaped = false
        var pendingCommaLine: Int?
        for byte in data {
            if byte == UInt8(ascii: "\n") { line += 1 }
            if inString {
                if escaped { escaped = false } else if byte == UInt8(ascii: "\\") { escaped = true } else if byte == UInt8(ascii: "\"") { inString = false }
                continue
            }
            switch byte {
            case UInt8(ascii: "\""): inString = true; pendingCommaLine = nil
            case UInt8(ascii: ","): pendingCommaLine = line
            case UInt8(ascii: "}"), UInt8(ascii: "]"): if let pendingCommaLine { return pendingCommaLine }
            case UInt8(ascii: " "), UInt8(ascii: "\n"), UInt8(ascii: "\r"), UInt8(ascii: "\t"): continue
            default: pendingCommaLine = nil
            }
        }
        return nil
    }
}
