import ArgusCore
import Foundation

struct InspectResult: Encodable {
    var schemaVersion = "1"
    var app: AppInfo
    var coordinateSpace = "screen points, origin top-left of main display"
    var truncated: Bool
    var elementCount: Int
    /// Set when elements were written to `--out` instead of inlined.
    var path: String?
    var elements: [ElementInfo]?
}
