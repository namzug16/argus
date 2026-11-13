import Foundation
import Testing
@testable import ArgusCore

struct ErrorGuidanceTests {
    @Test func everyErrorCarriesAHint() {
        #expect(ArgusError(.elementNotFound, "x").hint == ErrorCode.elementNotFound.defaultHint)
        #expect(ArgusError(.timeout, "x", hint: "specific").hint == "specific")
    }

    @Test func suggestsTyposAndAbbreviations() {
        #expect(Suggestions.closest(to: "clik", in: ["click", "clearText"]) == "click")
        #expect(Suggestions.closest(to: "strat", in: ["strategy", "target"]) == "strategy")
        #expect(Suggestions.closest(to: "button.incremnt", in: ["button.increment", "button.save"]) == "button.increment")
        #expect(Suggestions.closest(to: "zzz", in: ["click"]) == nil)
    }

    @Test func diagnosticsExplainTheFix() throws {
        let files = try TestFiles()
        try files.write("app.elements.json", TestFiles.registry)
        let url = try files.write("typo.test.json", """
        { "schemaVersion": "1", "name": "t", "app": { "bundleId": "x" }, "registry": "app.elements.json", "setings": {},
          "steps": [ { "clik": { "target": "button.save" } }, { "click": { "target": "button.save", "strategy": "mose" } },
                     { "typeText": { "target": "button.save" } } ] }
        """)
        let hints = Dictionary(TestLoader.load(url).diagnostics.map { ($0.jsonPath, $0.hint ?? "") }) { first, _ in first }
        #expect(hints["$.setings"]?.hasPrefix("Did you mean 'settings'?") == true)
        #expect(hints["$.steps[0]"] == "Did you mean 'click'?")
        #expect(hints["$.steps[1].click.strategy"]?.hasPrefix("Did you mean \"mouse\"?") == true)
        #expect(hints["$.steps[2].typeText"] == "Add \"text\": a quoted string.")
    }

    @Test func unknownRegistryNameSuggestsClosest() throws {
        let files = try TestFiles()
        try files.write("app.elements.json", TestFiles.registry)
        let url = try files.write("semantic.test.json", """
        { "schemaVersion": "1", "name": "t", "app": { "bundleId": "x" }, "registry": "app.elements.json",
          "steps": [ { "click": { "target": "button.sav" } } ] }
        """)
        let diagnostic = try #require(TestLoader.load(url).diagnostics.first)
        #expect(diagnostic.code == "UNKNOWN_SELECTOR")
        #expect(diagnostic.hint == "Did you mean 'button.save'?")
    }
}
