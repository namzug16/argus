import Foundation

nonisolated public struct RecoveryPolicy: Decodable, Sendable {
    public var maxRecoveries: Int?
    public var rules: [RecoveryRule]?
}
