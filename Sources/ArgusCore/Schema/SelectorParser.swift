import Foundation

nonisolated public enum SelectorParser {
    /// Parse an inline selector given on the command line, with the same strictness as test files.
    public static func parse(_ json: String) throws -> Selector {
        let data = Data(json.utf8)
        guard let value = try? JSONDecoder().decode(JSONValue.self, from: data) else {
            throw ArgusError(.invalidArguments, "Selector is not valid JSON")
        }
        var document = Schemas.test
        document.root = .ref("selector")
        if let problem = ShapeValidator.validate(value, against: document).first {
            throw ArgusError(.invalidArguments, problem.message, jsonPath: problem.jsonPath)
        }
        return try JSONDecoder().decode(Selector.self, from: data)
    }
}
