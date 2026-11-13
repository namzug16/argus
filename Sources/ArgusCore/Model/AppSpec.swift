import Foundation

nonisolated public struct AppSpec: Decodable, Sendable {
    public var bundleId: String?
    public var path: String?
}
