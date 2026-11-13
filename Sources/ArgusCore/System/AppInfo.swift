import AppKit
import ApplicationServices
import Foundation

nonisolated public struct AppInfo: Codable, Sendable {
    public var name: String?
    public var bundleId: String?
    public var pid: Int32
    public var active: Bool?
    public var accessible: Bool?
}
