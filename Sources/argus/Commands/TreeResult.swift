import ArgusCore
import Foundation

struct TreeResult: Encodable {
    var schemaVersion = "1"
    var app: AppInfo
    var elementCount: Int
    var truncated: Bool
    /// Set when the tree was written to `--out` instead of inlined.
    var path: String?
    var tree: [ElementInfo]?
}
