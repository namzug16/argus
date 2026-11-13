import Foundation

/// Structural validation of untyped JSON against a `ShapeDocument`, collecting every problem.
nonisolated struct ShapeValidator {
    let document: ShapeDocument
    var diagnostics: [Diagnostic] = []

    static func validate(_ value: JSONValue, against document: ShapeDocument) -> [Diagnostic] {
        var validator = ShapeValidator(document: document)
        validator.check(value, document.root, path: "$")
        return validator.diagnostics
    }

    private mutating func fail(_ code: String, _ message: String, _ path: String, hint: String? = nil) {
        diagnostics.append(Diagnostic(code: code, message: message, jsonPath: path, hint: hint))
    }

    private mutating func typeMismatch(_ expected: String, _ value: JSONValue, _ path: String, shape: Shape) {
        fail("TYPE_MISMATCH", "Expected \(expected), found \(value.typeName)", path, hint: "Use \(example(shape)).")
    }

    /// A short, concrete description of what a value of `shape` looks like.
    private func example(_ shape: Shape) -> String {
        switch shape {
        case let .described(_, inner): example(inner)
        case let .ref(name):
            name == "target"
                ? "a registry name such as \"button.save\", or an inline selector such as {\"role\": \"AXButton\", \"identifier\": \"save\"}"
                : document.definitions[name].map(example) ?? "a valid \(name)"
        case let .string(enumValues): enumValues.map { "one of \($0.map { "\"\($0)\"" }.joined(separator: ", "))" } ?? "a quoted string"
        case let .integer(minimum): "a whole number ≥ \(minimum), without quotes (e.g. \(max(minimum, 1000)))"
        case .number: "a number without quotes"
        case .boolean: "true or false, without quotes"
        case let .array(element, _): "an array of \(example(element))"
        case let .object(properties, required):
            required.isEmpty
                ? "an object with any of: \(properties.keys.sorted().joined(separator: ", "))"
                : "an object with \(required.joined(separator: ", ")) (optional: \(properties.keys.filter { !required.contains($0) }.sorted().joined(separator: ", ")))"
        case .map: "an object mapping names to values"
        case let .tagged(tags, _): "an object with exactly one of: \(tags.keys.sorted().joined(separator: ", "))"
        case .stringOrObject:
            "a registry name such as \"button.save\", or an inline selector such as {\"role\": \"AXButton\", \"identifier\": \"save\"}"
        }
    }

    private mutating func check(_ value: JSONValue, _ shape: Shape, path: String) {
        switch shape {
        case let .described(_, inner):
            check(value, inner, path: path)
        case let .ref(name):
            guard let inner = document.definitions[name] else {
                fail("INTERNAL_ERROR", "Schema definition '\(name)' is missing", path)
                return
            }
            check(value, inner, path: path)
        case let .string(enumValues):
            guard case let .string(string) = value else { return typeMismatch("string", value, path, shape: shape) }
            if let enumValues, !enumValues.contains(string) {
                let suggestion = Suggestions.closest(to: string, in: enumValues).map { "Did you mean \"\($0)\"? " } ?? ""
                fail("INVALID_VALUE", "'\(string)' is not an allowed value", path,
                     hint: "\(suggestion)Allowed: \(enumValues.map { "\"\($0)\"" }.joined(separator: ", ")).")
            }
        case let .integer(minimum):
            guard case let .int(number) = value else { return typeMismatch("integer", value, path, shape: shape) }
            if number < minimum {
                fail("INVALID_VALUE", "Must be ≥ \(minimum), found \(number)", path, hint: "Use a value of at least \(minimum).")
            }
        case .number:
            switch value {
            case .int, .double: return
            default: typeMismatch("number", value, path, shape: shape)
            }
        case .boolean:
            guard case .bool = value else { return typeMismatch("boolean", value, path, shape: shape) }
        case let .array(element, minItems):
            guard case let .array(items) = value else { return typeMismatch("array", value, path, shape: shape) }
            if items.count < minItems {
                fail("INVALID_VALUE", "Needs at least \(minItems) item(s), found \(items.count)", path,
                     hint: "Add \(example(element)).")
            }
            for (index, item) in items.enumerated() {
                check(item, element, path: JSONPath.index(path, index))
            }
        case let .object(properties, required):
            guard case let .object(fields) = value else { return typeMismatch("object", value, path, shape: shape) }
            checkFields(fields, properties, required: required, path: path)
        case let .map(element):
            guard case let .object(fields) = value else { return typeMismatch("object", value, path, shape: shape) }
            for key in fields.keys.sorted() {
                check(fields[key] ?? .null, element, path: JSONPath.key(path, key))
            }
        case let .tagged(tags, extra):
            guard case let .object(fields) = value else { return typeMismatch("object", value, path, shape: shape) }
            let present = fields.keys.filter { tags[$0] != nil }.sorted()
            guard present.count == 1, let tag = present.first, let tagShape = tags[tag] else {
                let options = tags.keys.sorted().joined(separator: ", ")
                let unknown = fields.keys.filter { tags[$0] == nil && extra[$0] == nil }.sorted()
                if present.count > 1 {
                    fail("INVALID_VARIANT", "One object holds several variants (\(present.joined(separator: ", "))); exactly one is allowed", path,
                         hint: "Split them into separate array entries, one per object, e.g. [{\"\(present[0])\": …}, {\"\(present[1])\": …}].")
                } else {
                    let guess = unknown.lazy.compactMap { Suggestions.closest(to: $0, in: tags.keys) }.first
                    fail("INVALID_VARIANT", "Expected exactly one of: \(options)" + (unknown.isEmpty ? " (found none)" : " (found unknown: \(unknown.joined(separator: ", ")))"), path,
                         hint: guess.map { "Did you mean '\($0)'?" } ?? "Use one of: \(options).")
                }
                if present.count > 1 { return }
                for key in unknown where Suggestions.closest(to: key, in: tags.keys) == nil {
                    fail("UNKNOWN_KEY", "Unknown key '\(key)'", JSONPath.key(path, key), hint: "Remove it.")
                }
                return
            }
            var properties = extra
            properties[tag] = tagShape
            checkFields(fields, properties, required: [tag], path: path)
        case let .stringOrObject(inner):
            switch value {
            case .string: return
            case .object: check(value, inner, path: path)
            default: typeMismatch("string or object", value, path, shape: shape)
            }
        }
    }

    private mutating func checkFields(_ fields: [String: JSONValue], _ properties: [String: Shape], required: [String], path: String) {
        for key in required where fields[key] == nil {
            fail("MISSING_KEY", "Missing required key '\(key)'", path,
                 hint: "Add \"\(key)\": \(properties[key].map(example) ?? "a value").")
        }
        for key in fields.keys.sorted() {
            let fieldPath = JSONPath.key(path, key)
            guard let shape = properties[key] else {
                let known = properties.keys.sorted().joined(separator: ", ")
                let suggestion = Suggestions.closest(to: key, in: properties.keys).map { "Did you mean '\($0)'? " } ?? "Remove it. "
                fail("UNKNOWN_KEY", "Unknown key '\(key)'", fieldPath,
                     hint: "\(suggestion)Allowed keys here: \(known.isEmpty ? "none" : known).")
                continue
            }
            check(fields[key] ?? .null, shape, path: fieldPath)
        }
    }
}
