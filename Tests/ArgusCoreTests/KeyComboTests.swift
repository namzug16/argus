import CoreGraphics
import Testing
@testable import ArgusCore

struct KeyComboTests {
    @Test func parsesModifiersAndKey() throws {
        let combo = try KeyCombo.parse("Cmd+Shift+N")
        #expect(combo.keyCode == 45)
        #expect(combo.flags == [.maskCommand, .maskShift])
    }

    @Test func parsesNamedKeysAndPlus() throws {
        #expect(try KeyCombo.parse("return").keyCode == 36)
        #expect(try KeyCombo.parse("ctrl+=").flags == .maskControl)
    }

    @Test(arguments: ["", "cmd+", "hyper+a", "cmd+nokey"])
    func rejectsInvalid(_ text: String) {
        #expect(throws: ArgusError.self) { try KeyCombo.parse(text) }
    }
}
