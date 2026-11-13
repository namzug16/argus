import Foundation

/// Declarative description of a JSON document. One definition drives both the emitted
/// JSON Schema and structural validation, so the two cannot drift apart.
nonisolated public indirect enum Shape: Sendable {
    case string(enumValues: [String]? = nil)
    case integer(minimum: Int = 0)
    case number
    case boolean
    case array(Shape, minItems: Int = 0)
    /// Fixed keys; unknown keys are errors.
    case object([String: Shape], required: [String] = [])
    /// Free-form keys, uniform values.
    case map(Shape)
    /// Exactly one key from `tags` (the variant), plus any of `extra`.
    case tagged([String: Shape], extra: [String: Shape] = [:])
    /// A registry name or an inline object.
    case stringOrObject(Shape)
    case ref(String)
    case described(String, Shape)
}

nonisolated public struct ShapeDocument: Sendable {
    public var id: String
    public var title: String
    public var root: Shape
    public var definitions: [String: Shape]
}
