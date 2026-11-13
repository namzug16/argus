import Foundation
import Testing
@testable import ArgusCore

struct TestLoaderTests {
    @Test func validTestLoadsWithRegistry() throws {
        let files = try TestFiles()
        try files.write("app.elements.json", TestFiles.registry)
        let url = try files.write("ok.test.json", """
        { "schemaVersion": "1", "name": "ok", "app": { "bundleId": "com.example" }, "registry": "app.elements.json",
          "ownedPaths": ["out"],
          "prepare": [ { "launchApp": {} }, { "removePath": { "path": "out/file.txt" } } ],
          "steps": [ { "click": { "target": "button.save" } }, { "pressKey": { "keys": "cmd+shift+n" } },
                     { "typeText": { "target": { "role": "AXTextField", "within": "window.main" }, "text": "hi", "sensitive": true } },
                     { "waitFor": { "any": [ { "exists": "window.main" }, { "fileExists": { "path": "out/file.txt" } } ], "timeoutMs": 50 } } ],
          "expect": { "not": { "exists": "button.save" }, "stableForMs": 10 },
          "recovery": { "rules": [ { "id": "focus", "when": { "appFocused": false }, "actions": [ { "focusApp": {} } ], "resume": "retryReadiness" } ] }
        }
        """)
        let (test, diagnostics) = TestLoader.load(url)
        #expect(diagnostics.isEmpty, "\(diagnostics)")
        let loaded = try #require(test)
        #expect(loaded.definition.steps.count == 4)
        #expect(loaded.registry["button.save"]?.within == .registry("window.main"))
        #expect(loaded.definition.expect?.stableForMs == 10)
    }

    @Test func structuralErrorsCarryJSONPaths() throws {
        let files = try TestFiles()
        let url = try files.write("bad.test.json", """
        { "schemaVersion": "1", "name": "bad", "app": { "bundleId": "x" }, "extra": 1,
          "steps": [ { "click": { "target": "a", "strat": "ax" } }, { "click": {}, "wait": { "ms": 1 } },
                     { "wait": { "ms": -5 } }, { "assert": { "exists": 3 } } ] }
        """)
        let codes = TestLoader.load(url).diagnostics.map { "\($0.code) \($0.jsonPath)" }
        #expect(codes.contains("UNKNOWN_KEY $.extra"))
        #expect(codes.contains("UNKNOWN_KEY $.steps[0].click.strat"))
        #expect(codes.contains("INVALID_VARIANT $.steps[1]"))
        #expect(codes.contains("INVALID_VALUE $.steps[2].wait.ms"))
        #expect(codes.contains("TYPE_MISMATCH $.steps[3].assert.exists"))
    }

    @Test func semanticErrors() throws {
        let files = try TestFiles()
        try files.write("app.elements.json", TestFiles.registry)
        let url = try files.write("bad.test.json", """
        { "schemaVersion": "1", "name": "bad", "app": {}, "registry": "app.elements.json", "ownedPaths": ["/"],
          "steps": [ { "click": { "target": "nope" } }, { "pressKey": { "keys": "hyper+x" } },
                     { "removePath": { "path": "../escape" } } ],
          "invariants": [ { "all": [ { "exists": "ghost" } ] } ],
          "expect": { "any": [ { "titleEquals": { "target": { "role": "AXWindow", "within": "nowhere" }, "title": "x" } },
                               { "processRunning": {} } ] } }
        """)
        let codes = TestLoader.load(url).diagnostics.map { "\($0.code) \($0.jsonPath)" }
        #expect(codes.contains("MISSING_APP $.app"))
        #expect(codes.contains("PATH_NOT_ALLOWED $.ownedPaths[0]"))
        #expect(codes.contains("UNKNOWN_SELECTOR $.steps[0].click.target"))
        #expect(codes.contains("INVALID_KEYS $.steps[1].pressKey.keys"))
        #expect(codes.contains("PATH_NOT_ALLOWED $.steps[2].removePath.path"))
        #expect(codes.contains("UNKNOWN_SELECTOR $.invariants[0].all[0].exists"))
        #expect(codes.contains("UNKNOWN_SELECTOR $.expect.any[0].titleEquals.target.within"))
        #expect(codes.contains("MISSING_KEY $.expect.any[1].processRunning"))
    }

    @Test func registryCyclesAndDanglingScopesAreRejected() throws {
        let files = try TestFiles()
        let url = try files.write("loop.elements.json", """
        { "schemaVersion": "1", "elements": {
          "a": { "role": "AXGroup", "within": "b" }, "b": { "role": "AXGroup", "within": "a" },
          "c": { "role": "AXGroup", "within": "missing" } } }
        """)
        let codes = TestLoader.loadRegistry(url).1.map(\.code)
        #expect(codes == ["CYCLIC_REFERENCE", "CYCLIC_REFERENCE", "UNKNOWN_SELECTOR"])
    }

    @Test func invalidJSONIsReported() throws {
        let files = try TestFiles()
        let url = try files.write("broken.test.json", "{ \"schemaVersion\": \"1\", }")
        #expect(TestLoader.load(url).diagnostics.first?.code == "INVALID_JSON")
    }
}
