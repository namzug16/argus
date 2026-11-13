import ApplicationServices
import Foundation

/// Thin, short-lived wrapper over an `AXUIElement`. Never persist one across UI transitions.
public struct AXNode {
    public let element: AXUIElement

    public init(_ element: AXUIElement) { self.element = element }

    public static func application(_ pid: pid_t) -> AXNode {
        let element = AXUIElementCreateApplication(pid)
        // Bound every AX round trip so a hung app cannot hang the runner.
        AXUIElementSetMessagingTimeout(element, 2.0)
        return AXNode(element)
    }

    public func raw(_ attribute: String) -> (value: CFTypeRef?, error: AXError) {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return (value, error)
    }

    public func string(_ attribute: String) -> String? {
        guard let value = raw(attribute).value else { return nil }
        if let string = value as? String { return string.isEmpty ? nil : string }
        return nil
    }

    public func bool(_ attribute: String) -> Bool? {
        guard let value = raw(attribute).value, CFGetTypeID(value) == CFBooleanGetTypeID() else { return nil }
        return CFBooleanGetValue((value as! CFBoolean))
    }

    public func node(_ attribute: String) -> AXNode? {
        guard let value = raw(attribute).value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return AXNode(value as! AXUIElement)
    }

    public func nodes(_ attribute: String) -> [AXNode] {
        guard let array = raw(attribute).value as? [AnyObject] else { return [] }
        return array.compactMap { item in
            CFGetTypeID(item) == AXUIElementGetTypeID() ? AXNode(item as! AXUIElement) : nil
        }
    }

    public var role: String? { string(kAXRoleAttribute) }
    public var subrole: String? { string(kAXSubroleAttribute) }
    public var identifier: String? { string(kAXIdentifierAttribute) }
    public var title: String? { string(kAXTitleAttribute) }
    public var descriptionText: String? { string(kAXDescriptionAttribute) }
    public var placeholder: String? { string(kAXPlaceholderValueAttribute) }
    public var enabled: Bool? { bool(kAXEnabledAttribute) }
    public var focused: Bool? { bool(kAXFocusedAttribute) }
    public var selected: Bool? { bool(kAXSelectedAttribute) }
    public var hidden: Bool? { bool(kAXHiddenAttribute) }
    public var minimized: Bool? { bool(kAXMinimizedAttribute) }
    public var children: [AXNode] { nodes(kAXChildrenAttribute) }
    public var windows: [AXNode] { nodes(kAXWindowsAttribute) }
    public var parent: AXNode? { node(kAXParentAttribute) }
    public var window: AXNode? { node(kAXWindowAttribute) }

    /// The AX value rendered as a string; numbers and booleans are stringified, other types omitted.
    public var value: String? {
        guard let value = raw(kAXValueAttribute).value else { return nil }
        if let string = value as? String { return string }
        if CFGetTypeID(value) == CFBooleanGetTypeID() { return CFBooleanGetValue((value as! CFBoolean)) ? "1" : "0" }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    public var frame: Rect? {
        guard let positionValue = raw(kAXPositionAttribute).value,
              let sizeValue = raw(kAXSizeAttribute).value,
              CFGetTypeID(positionValue) == AXValueGetTypeID(),
              CFGetTypeID(sizeValue) == AXValueGetTypeID()
        else { return nil }
        var point = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(positionValue as! AXValue, .cgPoint, &point),
              AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        else { return nil }
        return Rect(CGRect(origin: point, size: size))
    }

    public var actions: [String] {
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success else { return [] }
        return (names as? [String]) ?? []
    }

    public func isAttributeSettable(_ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success && settable.boolValue
    }

    public func perform(_ action: String) -> AXError {
        AXUIElementPerformAction(element, action as CFString)
    }

    @discardableResult
    public func set(_ attribute: String, _ value: CFTypeRef) -> AXError {
        AXUIElementSetAttributeValue(element, attribute as CFString, value)
    }

    public func isSame(as other: AXNode) -> Bool { CFEqual(element, other.element) }
}

extension AXNode {
    /// Walks up from a sheet or drawer to the window that hosts it.
    public var topLevelWindow: AXNode {
        var node = self
        var hops = 0
        while node.role != "AXWindow", let parent = node.parent, hops < 8 {
            node = parent
            hops += 1
        }
        return node
    }

    func field(_ field: Selector.Field) -> String? {
        switch field {
        case .role: role
        case .subrole: subrole
        case .identifier: identifier
        case .title: title
        case .description: descriptionText
        case .value: value
        case .placeholder: placeholder
        }
    }
}
