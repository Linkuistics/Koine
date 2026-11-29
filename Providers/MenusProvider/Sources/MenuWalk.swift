import ApplicationServices
import Foundation

/// An Accessibility element that the provider holds, compared by `CFEqual` and hashed by `CFHash`, so that one element
/// keeps one token across reads (docs/specs/app-menus.md, "Item references").
struct HeldElement: Hashable, @unchecked Sendable {
    let element: AXUIElement

    static func == (lhs: HeldElement, rhs: HeldElement) -> Bool { CFEqual(lhs.element, rhs.element) }

    func hash(into hasher: inout Hasher) { hasher.combine(CFHash(element)) }
}

/// The walk of the menu bar of one app (docs/specs/app-menus.md, "Reading"). It reads attributes only and performs no
/// action, so it opens no menu, brings no app to the front and sends no key. The macOS SDK headers of HIServices
/// (AXAttributeConstants.h, AXRoleConstants.h and AXUIElement.h) name each attribute that it reads.
///
/// Before each Accessibility call, it sets the messaging timeout of the element from the one deadline of the read. It
/// starts no call after the deadline or after the engine cancels the request. A failed call fails the whole walk.
struct MenuWalk {
    let deadline: ReadDeadline

    /// The attributes of one menu item, read in one `AXUIElementCopyMultipleAttributeValues` call. Their order is the
    /// order of `itemFacts`.
    private static let itemAttributes = [
        kAXTitleAttribute, kAXEnabledAttribute, kAXMenuItemMarkCharAttribute, kAXMenuItemCmdCharAttribute,
        kAXMenuItemCmdVirtualKeyAttribute, kAXMenuItemCmdGlyphAttribute, kAXMenuItemCmdModifiersAttribute,
        kAXIdentifierAttribute, kAXChildrenAttribute,
    ]

    /// The attributes of one menu bar item, in one call.
    private static let barAttributes = [kAXTitleAttribute, kAXEnabledAttribute, kAXChildrenAttribute]

    /// Walks the menu bar items that `kind` covers. `.noMenuBar` when the app gives no `AXMenuBar` attribute.
    func walk(_ pid: pid_t, kind: ReadKind) -> Result<WalkResult<HeldElement>, ReadFailure> {
        do {
            let app = AXUIElementCreateApplication(pid)
            guard let bar = try attribute(app, kAXMenuBarAttribute).flatMap(Self.element) else {
                return .success(.noMenuBar)
            }
            let places = try children(bar)
            var nodes: [BarNode<HeldElement>] = []
            for place in kind.covers(places.count) { nodes.append(try barNode(places[place])) }
            return .success(.bar(nodes))
        } catch let failure as ReadFailure {
            return .failure(failure)
        } catch {
            return .failure(.failed("The menu bar could not be read."))
        }
    }

    private func barNode(_ element: AXUIElement) throws -> BarNode<HeldElement> {
        let values = try attributes(element, Self.barAttributes)
        let menu = try menuChild(of: values[2])
        return BarNode(
            title: values[0] as? String, enabled: Self.bool(values[1]), menu: try menu.map { try menuNode($0) }
        )
    }

    private func menuNode(_ menu: AXUIElement) throws -> MenuNode<HeldElement> {
        var items: [ItemNode<HeldElement>] = []
        for item in try children(menu) { items.append(try itemNode(item)) }
        return MenuNode(element: HeldElement(element: menu), items: items)
    }

    private func itemNode(_ element: AXUIElement) throws -> ItemNode<HeldElement> {
        let values = try attributes(element, Self.itemAttributes)
        let facts = ItemFacts(
            title: values[0] as? String, enabled: Self.bool(values[1]), markCharacter: values[2] as? String,
            shortcut: ShortcutFacts(
                character: values[3] as? String, keyCode: Self.int(values[4]), glyph: Self.int(values[5]),
                mask: Self.int(values[6])
            ),
            identifier: values[7] as? String
        )
        let submenu = try menuChild(of: values[8])
        return ItemNode(facts: facts, element: HeldElement(element: element), submenu: try submenu.map { try menuNode($0) })
    }

    /// The `AXMenu` child among the children that an item gave, if it has one.
    private func menuChild(of children: AnyObject?) throws -> AXUIElement? {
        for child in Self.elements(children) where try attribute(child, kAXRoleAttribute) as? String == kAXMenuRole {
            return child
        }
        return nil
    }

    // MARK: Calls under the deadline

    /// Sets the messaging timeout of the element for the next call. Throws when the read must start no call.
    private func prepare(_ element: AXUIElement) throws {
        guard let timeout = deadline.callTimeout(at: .now, cancelled: Task.isCancelled) else {
            throw ReadFailure.failed(
                Task.isCancelled
                    ? "The request was cancelled, so Koine stopped the read."
                    : "The read did not finish within 4 s. Read again.")
        }
        AXUIElementSetMessagingTimeout(element, timeout)
    }

    private func attribute(_ element: AXUIElement, _ name: String) throws -> AnyObject? {
        try prepare(element)
        var value: AnyObject?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        switch error {
        case .success: return value
        case .noValue, .attributeUnsupported: return nil
        default: throw Self.failure(error)
        }
    }

    private func children(_ element: AXUIElement) throws -> [AXUIElement] {
        Self.elements(try attribute(element, kAXChildrenAttribute))
    }

    /// The values of several attributes in one call. A value that the element does not give is nil. Any other error,
    /// for the call or for one value, fails the walk.
    private func attributes(_ element: AXUIElement, _ names: [String]) throws -> [AnyObject?] {
        try prepare(element)
        var values: CFArray?
        let error = AXUIElementCopyMultipleAttributeValues(element, names as CFArray, [], &values)
        guard error == .success else { throw Self.failure(error) }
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
            default: throw Self.failure(code)
            }
        }
    }

    private static func failure(_ error: AXError) -> ReadFailure {
        switch error {
        case .cannotComplete: .failed("The app did not answer in time.")
        case .invalidUIElement: .failed("A menu element is no longer valid. Read again.")
        default: .failed("An Accessibility call failed with error \(error.rawValue).")
        }
    }

    // MARK: Plain values

    private static func element(_ value: AnyObject) -> AXUIElement? {
        CFGetTypeID(value) == AXUIElementGetTypeID() ? (value as! AXUIElement) : nil
    }

    private static func elements(_ value: AnyObject?) -> [AXUIElement] {
        guard let list = value as? [AnyObject] else { return [] }
        return list.compactMap(element)
    }

    private static func bool(_ value: AnyObject?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }

    private static func int(_ value: AnyObject?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        return number.intValue
    }
}
