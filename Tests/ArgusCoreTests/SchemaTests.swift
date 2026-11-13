import Foundation
import Testing
@testable import ArgusCore

struct SchemaTests {
    @Test(arguments: Schemas.kinds)
    func emitsDraft2020Document(_ kind: String) throws {
        let document = try #require(Schemas.document(kind: kind))
        guard case let .object(root) = SchemaEmitter.emit(document) else {
            Issue.record("schema is not an object")
            return
        }
        #expect(root["$schema"] == .string("https://json-schema.org/draft/2020-12/schema"))
        #expect(root["type"] == .string("object") || root["oneOf"] != nil)
    }

    @Test func everyReferenceResolves() throws {
        for kind in Schemas.kinds {
            let document = try #require(Schemas.document(kind: kind))
            let json = String(decoding: try JSONFiles.encode(SchemaEmitter.emit(document)), as: UTF8.self)
            let references = json.matches(of: /"#\/\$defs\/(\w+)"/).map { String($0.1) }
            for name in references {
                #expect(document.definitions[name] != nil, "\(kind) references missing $defs/\(name)")
            }
        }
    }

    @Test func inlineSelectorParsingIsStrict() {
        #expect(throws: ArgusError.self) { try SelectorParser.parse(#"{"role":"AXButton","titel":"Save"}"#) }
        #expect((try? SelectorParser.parse(#"{"role":"AXButton","title":"Save"}"#))?.title == "Save")
    }
}
