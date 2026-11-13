import Foundation

nonisolated public struct FailureEvidenceOptions: Decodable, Sendable {
    public var screenshot: Bool?
    public var annotateScreenshot: Bool?
    public var accessibilityTree: Bool?
}
