import Foundation

nonisolated public struct TestSettings: Decodable, Sendable {
    public var actionTimeoutMs: Int?
    public var assertionTimeoutMs: Int?
    public var testTimeoutMs: Int?
    public var pollIntervalMs: Int?
    public var stableForMs: Int?

    public var actionTimeout: Int { actionTimeoutMs ?? 10_000 }
    public var assertionTimeout: Int { assertionTimeoutMs ?? 10_000 }
    public var testTimeout: Int { testTimeoutMs ?? 300_000 }
    public var pollInterval: Int { pollIntervalMs ?? 100 }
    public var stableFor: Int { stableForMs ?? 100 }
}
