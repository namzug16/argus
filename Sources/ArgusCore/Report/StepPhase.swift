import Foundation

nonisolated public enum StepPhase: String, Codable, Sendable {
    case prepare, steps, expect, cleanup, recovery
}
