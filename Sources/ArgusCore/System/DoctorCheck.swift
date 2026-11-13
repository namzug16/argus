import AppKit
import ApplicationServices
import Foundation

nonisolated public struct DoctorCheck: Codable, Sendable {
    public var name: String
    public var ok: Bool
    public var required: Bool
    public var detail: String
    public var hint: String?
}
