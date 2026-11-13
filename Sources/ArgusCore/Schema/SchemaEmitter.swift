import Foundation

/// Renders a `ShapeDocument` as a JSON Schema (draft 2020-12) document.
nonisolated public enum SchemaEmitter {
    public static func emit(_ document: ShapeDocument) -> JSONValue {
        guard case var .object(root) = schema(document.root) else { return .null }
        root["$schema"] = .string("https://json-schema.org/draft/2020-12/schema")
        root["$id"] = .string(document.id)
        root["title"] = .string(document.title)
        if !document.definitions.isEmpty {
            root["$defs"] = .object(document.definitions.mapValues(schema))
        }
        return .object(root)
    }

    static func schema(_ shape: Shape) -> JSONValue {
        switch shape {
        case let .described(text, inner):
            guard case var .object(fields) = schema(inner) else { return schema(inner) }
            fields["description"] = .string(text)
            return .object(fields)
        case let .ref(name):
            return .object(["$ref": .string("#/$defs/\(name)")])
        case let .string(enumValues):
            var fields: [String: JSONValue] = ["type": .string("string")]
            if let enumValues { fields["enum"] = .array(enumValues.map(JSONValue.string)) }
            return .object(fields)
        case let .integer(minimum):
            return .object(["type": .string("integer"), "minimum": .int(minimum)])
        case .number:
            return .object(["type": .string("number")])
        case .boolean:
            return .object(["type": .string("boolean")])
        case let .array(element, minItems):
            var fields: [String: JSONValue] = ["type": .string("array"), "items": schema(element)]
            if minItems > 0 { fields["minItems"] = .int(minItems) }
            return .object(fields)
        case let .object(properties, required):
            return object(properties, required: required)
        case let .map(element):
            return .object(["type": .string("object"), "additionalProperties": schema(element)])
        case let .tagged(tags, extra):
            let variants = tags.keys.sorted().map { tag in
                var properties = extra
                properties[tag] = tags[tag]
                return object(properties, required: [tag])
            }
            return .object(["oneOf": .array(variants)])
        case let .stringOrObject(inner):
            return .object(["oneOf": .array([
                .object(["type": .string("string"), "description": .string("Registry element name")]),
                schema(inner),
            ])])
        }
    }

    private static func object(_ properties: [String: Shape], required: [String]) -> JSONValue {
        var fields: [String: JSONValue] = [
            "type": .string("object"),
            "properties": .object(properties.mapValues(schema)),
            "additionalProperties": .bool(false),
        ]
        if !required.isEmpty { fields["required"] = .array(required.map(JSONValue.string)) }
        return .object(fields)
    }
}
