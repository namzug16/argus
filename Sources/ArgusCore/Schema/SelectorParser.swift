import Foundation

nonisolated public enum SelectorParser {
    /// Parse an inline selector given on the command line, with the same strictness as test files.
    public static func parse(_ json: String) throws -> Selector {
        let data = Data(json.utf8)
        guard let value = try? JSONDecoder().decode(JSONValue.self, from: data) else {
            throw ArgusError(.invalidArguments, "--selector is not valid JSON",
                             hint: "Quote it for the shell, e.g. --selector '{\"role\":\"AXButton\",\"identifier\":\"save\"}'.")
        }
        var document = Schemas.test
        document.root = .ref("selector")
        if let problem = ShapeValidator.validate(value, against: document).first {
            throw ArgusError(.invalidArguments, "--selector: \(problem.message)", jsonPath: problem.jsonPath, hint: problem.hint)
        }
        return try JSONDecoder().decode(Selector.self, from: data)
    }
}
