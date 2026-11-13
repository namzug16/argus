import ArgusCore
import Foundation

struct ScreenshotResult: Encodable {
    var schemaVersion = "1"
    var app: AppInfo?
    var files: EvidencePaths
    var annotations: [Annotation]?
}
