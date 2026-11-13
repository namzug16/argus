import Foundation

struct ValidatedFile: Encodable {
    var file: String
    var kind: String
    var valid: Bool
    var name: String?
}
