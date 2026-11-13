import ArgumentParser
import ArgusCore
import Foundation

struct AppsResult: Encodable {
    var schemaVersion = "1"
    var apps: [AppInfo]
}
