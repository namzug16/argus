import ArgusCore
import Foundation

struct InspectResult: Encodable {
    var schemaVersion = "1"
    var app: AppInfo
    var coordinateSpace = "screen points, origin top-left of main display"
    var truncated: Bool
    var elements: [ElementInfo]
}
