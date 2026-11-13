import ArgumentParser
import ArgusCore
import Foundation

struct ErrorEnvelope: Encodable {
    var schemaVersion = "1"
    var ok = false
    var error: ArgusError
}
