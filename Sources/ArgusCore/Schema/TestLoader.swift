import Foundation

/// Reads, structurally validates, decodes, and semantically checks test and registry files.
nonisolated public enum TestLoader {
    public static func load(_ url: URL) -> (test: LoadedTest?, diagnostics: [Diagnostic]) {
        let file = url.standardizedFileURL
        let (definition, diagnostics) = decode(TestDefinition.self, from: file, document: Schemas.test)
        guard let definition else { return (nil, diagnostics) }

        var registry: [String: Selector] = [:]
        var registryFile: URL?
        if let registryPath = definition.registry {
            let registryURL = PathResolver.canonical(registryPath, relativeTo: file.deletingLastPathComponent())
            registryFile = registryURL
            guard FileManager.default.fileExists(atPath: registryURL.path) else {
                return (nil, [Diagnostic(code: "REGISTRY_NOT_FOUND", message: "Registry file not found: \(registryURL.path)",
                                         file: file.path, jsonPath: "$.registry")])
            }
            let (parsed, registryDiagnostics) = loadRegistry(registryURL)
            guard let parsed else { return (nil, registryDiagnostics) }
            registry = parsed.elements
        }
        let test = LoadedTest(definition: definition, file: file, registry: registry, registryFile: registryFile)
        let semantic = SemanticValidator.check(test)
        return (semantic.isEmpty ? test : nil, semantic)
    }

    public static func loadRegistry(_ url: URL) -> (RegistryFile?, [Diagnostic]) {
        let (registry, diagnostics) = decode(RegistryFile.self, from: url, document: Schemas.registry)
        guard let registry else { return (nil, diagnostics) }
        let cycles = SemanticValidator.registryCycles(registry.elements).map { name in
            Diagnostic(code: "CYCLIC_REFERENCE", message: "'within' references form a cycle through '\(name)'",
                       file: url.path, jsonPath: JSONPath.key("$.elements", name))
        }
        let dangling = SemanticValidator.danglingScopes(registry.elements).map { name, missing in
            Diagnostic(code: "UNKNOWN_SELECTOR", message: "'within' references undefined element '\(missing)'",
                       file: url.path, jsonPath: JSONPath.key(JSONPath.key("$.elements", name), "within"))
        }
        let problems = cycles + dangling
        return (problems.isEmpty ? registry : nil, problems)
    }

    static func decode<T: Decodable>(_ type: T.Type, from file: URL, document: ShapeDocument) -> (T?, [Diagnostic]) {
        func failure(_ code: String, _ message: String) -> (T?, [Diagnostic]) {
            (nil, [Diagnostic(code: code, message: message, file: file.path, jsonPath: "$")])
        }
        guard let data = FileManager.default.contents(atPath: file.path) else {
            return failure("FILE_NOT_FOUND", "Cannot read \(file.path)")
        }
        if let line = StrictJSON.trailingCommaLine(in: data) {
            return failure("INVALID_JSON", "Not valid strict JSON: trailing comma on line \(line)")
        }
        let json: JSONValue
        do {
            json = try JSONDecoder().decode(JSONValue.self, from: data)
        } catch {
            return failure("INVALID_JSON", "Not valid strict JSON: \(describe(error))")
        }
        let structural = ShapeValidator.validate(json, against: document).map { diagnostic in
            var diagnostic = diagnostic
            diagnostic.file = file.path
            return diagnostic
        }
        guard structural.isEmpty else { return (nil, structural) }
        do {
            return (try JSONDecoder().decode(T.self, from: data), [])
        } catch {
            return failure("INVALID_STRUCTURE", describe(error))
        }
    }

    private static func describe(_ error: any Error) -> String {
        switch error {
        case let DecodingError.dataCorrupted(context),
             let DecodingError.keyNotFound(_, context),
             let DecodingError.typeMismatch(_, context),
             let DecodingError.valueNotFound(_, context):
            let underlying = (context.underlyingError as NSError?)?.userInfo[NSDebugDescriptionErrorKey] as? String
            return [context.debugDescription, underlying].compactMap(\.self).joined(separator: ": ")
        default:
            return error.localizedDescription
        }
    }
}
