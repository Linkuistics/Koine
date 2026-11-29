import ApplicationServices
import Foundation

/// An Accessibility element that the provider holds, compared by `CFEqual` and hashed by `CFHash`, so that one element
/// keeps one token across reads (docs/specs/app-menus.md, "Item references").
struct HeldElement: Hashable, @unchecked Sendable {
    let element: AXUIElement

    static func == (lhs: HeldElement, rhs: HeldElement) -> Bool { CFEqual(lhs.element, rhs.element) }

    func hash(into hasher: inout Hasher) { hasher.combine(CFHash(element)) }
}

/// The Accessibility calls of one read or one press, under its one deadline (docs/specs/app-menus.md, "Reading" and
/// "Pressing an item of the app"). Before each call, it sets the messaging timeout of the element from the deadline. It
/// starts no call after the deadline or after the engine cancels the request. A failed call throws `ReadFailure`.
struct AccessibilityCalls {
    enum Operation { case read, press }

    let deadline: ReadDeadline
    let operation: Operation

    /// Sets the messaging timeout of the element for the next call. Throws when the operation must start no call.
    func prepare(_ element: AXUIElement) throws {
        guard let timeout = deadline.callTimeout(at: .now, cancelled: Task.isCancelled) else {
            switch (operation, Task.isCancelled) {
            case (.read, true): throw ReadFailure.failed("The request was cancelled, so Koine stopped the read.")
            case (.read, false): throw ReadFailure.failed("The read did not finish within 4 s. Read again.")
            case (.press, true): throw ReadFailure.failed("The request was cancelled, so Koine pressed nothing.")
            case (.press, false):
                throw ReadFailure.failed("The check before the press did not finish within 4 s, so Koine pressed nothing.")
            }
        }
        AXUIElementSetMessagingTimeout(element, timeout)
    }

    /// The value of one attribute. Nil when the element does not give it.
    func attribute(_ element: AXUIElement, _ name: String) throws -> AnyObject? {
        try prepare(element)
        var value: AnyObject?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        switch error {
        case .success: return value
        case .noValue, .attributeUnsupported: return nil
        default: throw failure(error)
        }
    }

    func children(_ element: AXUIElement) throws -> [AXUIElement] {
        Self.elements(try attribute(element, kAXChildrenAttribute))
    }

    /// The values of several attributes in one call. A value that the element does not give is nil. Any other error,
    /// for the call or for one value, throws. The SDK header AXUIElement.h states that a value which fails is an
    /// `AXValue` of type `kAXValueAXErrorType`.
    func attributes(_ element: AXUIElement, _ names: [String]) throws -> [AnyObject?] {
        try prepare(element)
        var values: CFArray?
        let error = AXUIElementCopyMultipleAttributeValues(element, names as CFArray, [], &values)
        guard error == .success else { throw failure(error) }
        let list = values as? [AnyObject] ?? []
        guard list.count == names.count else { throw ReadFailure.failed("A menu item gave an incomplete answer.") }
        return try list.map { value in
            guard CFGetTypeID(value) == AXValueGetTypeID(), AXValueGetType(value as! AXValue) == .axError else {
                return value is NSNull ? nil : value
            }
            var code = AXError.success
            AXValueGetValue(value as! AXValue, .axError, &code)
            switch code {
            case .noValue, .attributeUnsupported: return nil
            default: throw failure(code)
            }
        }
    }

    /// The `AXMenu` child among the children that an item gave, if it has one.
    func menuChild(of children: AnyObject?) throws -> AXUIElement? {
        for child in Self.elements(children) where try attribute(child, kAXRoleAttribute) as? String == kAXMenuRole {
            return child
        }
        return nil
    }

    func failure(_ error: AXError) -> ReadFailure {
        let again = operation == .read ? "Read again." : "Koine pressed nothing. Read the menu again."
        return switch error {
        case .cannotComplete: .failed("The app did not answer in time. \(again)")
        case .invalidUIElement: .failed("A menu element is no longer valid. \(again)")
        default: .failed("An Accessibility call failed with error \(error.rawValue). \(again)")
        }
    }

    // MARK: Plain values

    static func element(_ value: AnyObject) -> AXUIElement? {
        CFGetTypeID(value) == AXUIElementGetTypeID() ? (value as! AXUIElement) : nil
    }

    static func elements(_ value: AnyObject?) -> [AXUIElement] {
        guard let list = value as? [AnyObject] else { return [] }
        return list.compactMap(element)
    }

    static func bool(_ value: AnyObject?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }

    static func int(_ value: AnyObject?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        return number.intValue
    }
}
