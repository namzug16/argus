import CoreGraphics
import Foundation

/// A parsed shortcut like `cmd+shift+n`: one key plus modifier flags.
nonisolated public struct KeyCombo: Sendable {
    public var keyCode: CGKeyCode
    public var flags: CGEventFlags

    static let modifiers: [String: CGEventFlags] = [
        "cmd": .maskCommand, "command": .maskCommand,
        "shift": .maskShift,
        "alt": .maskAlternate, "option": .maskAlternate, "opt": .maskAlternate,
        "ctrl": .maskControl, "control": .maskControl,
        "fn": .maskSecondaryFn,
    ]

    /// ANSI virtual key codes (layout-independent positions).
    static let keyCodes: [String: CGKeyCode] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
        "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23,
        "=": 24, "9": 25, "7": 26, "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34,
        "p": 35, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43, "/": 44, "n": 45, "m": 46,
        ".": 47, "`": 50,
        "return": 36, "enter": 76, "tab": 48, "space": 49, "delete": 51, "backspace": 51, "escape": 53, "esc": 53,
        "forwarddelete": 117, "home": 115, "end": 119, "pageup": 116, "pagedown": 121,
        "left": 123, "right": 124, "down": 125, "up": 126,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100,
        "f9": 101, "f10": 109, "f11": 103, "f12": 111,
    ]

    public static func parse(_ text: String) throws -> KeyCombo {
        let parts = text.lowercased().split(separator: "+", omittingEmptySubsequences: false).map(String.init)
        guard let keyName = parts.last, !keyName.isEmpty else {
            throw ArgusError(.invalidConfiguration, "'\(text)' has no key after its modifiers",
                             hint: "End the shortcut with a key, e.g. \"cmd+s\"; to press plus itself use \"shift+=\".")
        }
        var flags: CGEventFlags = []
        for name in parts.dropLast() {
            guard let flag = modifiers[name] else {
                throw ArgusError(.invalidConfiguration, "Unknown modifier '\(name)' in '\(text)'",
                                 hint: (Suggestions.closest(to: name, in: modifiers.keys).map { "Did you mean '\($0)'? " } ?? "")
                                     + "Modifiers: cmd, shift, alt/option, ctrl, fn.")
            }
            flags.insert(flag)
        }
        guard let keyCode = keyCodes[keyName] else {
            throw ArgusError(.invalidConfiguration, "Unknown key '\(keyName)' in '\(text)'",
                             hint: (Suggestions.closest(to: keyName, in: keyCodes.keys).map { "Did you mean '\($0)'? " } ?? "") + "Keys: a-z, 0-9, punctuation, return, tab, space, delete, escape, arrows, f1-f12, home, end, pageup, pagedown")
        }
        return KeyCombo(keyCode: keyCode, flags: flags)
    }
}
