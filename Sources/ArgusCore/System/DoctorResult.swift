import AppKit
import ApplicationServices
import Foundation

nonisolated public struct DoctorResult: Codable, Sendable {
    public var schemaVersion = "1"
    public var ok: Bool
    public var checks: [DoctorCheck]
}
