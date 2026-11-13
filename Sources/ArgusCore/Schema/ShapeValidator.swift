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

    private mutating func fail(_ code: String, _ message: String, _ path: String) {
        diagnostics.append(Diagnostic(code: code, message: message, jsonPath: path))
    }

    private mutating func typeMismatch(_ expected: String, _ value: JSONValue, _ path: String) {
        fail("TYPE_MISMATCH", "Expected \(expected), found \(value.typeName)", path)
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
            guard case let .string(string) = value else { return typeMismatch("string", value, path) }
            if let enumValues, !enumValues.contains(string) {
                fail("INVALID_VALUE", "'\(string)' is not one of: \(enumValues.joined(separator: ", "))", path)
            }
        case let .integer(minimum):
            guard case let .int(number) = value else { return typeMismatch("integer", value, path) }
            if number < minimum { fail("INVALID_VALUE", "Must be ≥ \(minimum), found \(number)", path) }
        case .number:
            switch value {
            case .int, .double: return
            default: typeMismatch("number", value, path)
            }
        case .boolean:
            guard case .bool = value else { return typeMismatch("boolean", value, path) }
        case let .array(element, minItems):
            guard case let .array(items) = value else { return typeMismatch("array", value, path) }
            if items.count < minItems { fail("INVALID_VALUE", "Needs at least \(minItems) item(s)", path) }
            for (index, item) in items.enumerated() {
                check(item, element, path: JSONPath.index(path, index))
            }
        case let .object(properties, required):
            guard case let .object(fields) = value else { return typeMismatch("object", value, path) }
            checkFields(fields, properties, required: required, path: path)
        case let .map(element):
            guard case let .object(fields) = value else { return typeMismatch("object", value, path) }
            for key in fields.keys.sorted() {
                check(fields[key] ?? .null, element, path: JSONPath.key(path, key))
            }
        case let .tagged(tags, extra):
            guard case let .object(fields) = value else { return typeMismatch("object", value, path) }
            let present = fields.keys.filter { tags[$0] != nil }.sorted()
            guard present.count == 1, let tag = present.first, let tagShape = tags[tag] else {
                let options = tags.keys.sorted().joined(separator: ", ")
                let found = present.isEmpty ? "none" : present.joined(separator: ", ")
                fail("INVALID_VARIANT", "Expected exactly one of: \(options) (found: \(found))", path)
                let unknown = fields.keys.filter { tags[$0] == nil && extra[$0] == nil }.sorted()
                for key in unknown { fail("UNKNOWN_KEY", "Unknown key '\(key)'", JSONPath.key(path, key)) }
                return
            }
            var properties = extra
            properties[tag] = tagShape
            checkFields(fields, properties, required: [tag], path: path)
        case let .stringOrObject(inner):
            switch value {
            case .string: return
            case .object: check(value, inner, path: path)
            default: typeMismatch("string or object", value, path)
            }
        }
    }

    private mutating func checkFields(_ fields: [String: JSONValue], _ properties: [String: Shape], required: [String], path: String) {
        for key in required where fields[key] == nil {
            fail("MISSING_KEY", "Missing required key '\(key)'", path)
        }
        for key in fields.keys.sorted() {
            let fieldPath = JSONPath.key(path, key)
            guard let shape = properties[key] else {
                let known = properties.keys.sorted().joined(separator: ", ")
                fail("UNKNOWN_KEY", "Unknown key '\(key)' (allowed: \(known))", fieldPath)
                continue
            }
            check(fields[key] ?? .null, shape, path: fieldPath)
        }
    }
}
