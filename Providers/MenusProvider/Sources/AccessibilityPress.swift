import ApplicationServices
import Foundation

/// The Accessibility calls of one press, on the held elements (docs/specs/app-menus.md, "Pressing an item of the
/// app"). Every call runs under the one deadline of the press (`AccessibilityCalls`). Only `press` performs an action.
/// It adds no activation and no focus call, and it posts no event.
struct AccessibilityPress: PressSystem {
    let calls: AccessibilityCalls

    init(deadline: ReadDeadline) { calls = AccessibilityCalls(deadline: deadline, operation: .press) }

    /// The attributes of the pressed item, in one call, in this order.
    private static let pressedAttributes = [
        kAXTitleAttribute, kAXEnabledAttribute, kAXMenuItemCmdCharAttribute, kAXMenuItemCmdVirtualKeyAttribute,
        kAXMenuItemCmdGlyphAttribute, kAXMenuItemCmdModifiersAttribute, kAXChildrenAttribute,
    ]

    /// The attributes that the check digits cover for another item of the menu, in one call, in this order.
    private static let checkedAttributes = [
        kAXTitleAttribute, kAXMenuItemCmdCharAttribute, kAXMenuItemCmdVirtualKeyAttribute,
        kAXMenuItemCmdGlyphAttribute, kAXMenuItemCmdModifiersAttribute,
    ]

    /// A bound on the way up, so that a cycle of parents cannot hold a press until its deadline. The probe found no
    /// item deeper than three levels below the menu bar, and the machine contract limits a query to depth 16.
    private static let deepestWay = 32

    func items(of menu: HeldElement) throws -> [HeldElement] {
        try calls.children(menu.element).map(HeldElement.init)
    }

    /// Follows `AXParent` from the menu up to its menu bar item, through each item with a submenu and the menu that
    /// lists it. The SDK header AXAttributeConstants.h requires `AXParent` of every element except the application.
    /// Then it finds that menu bar item, by `CFEqual`, among the children of the live `AXMenuBar` of its app. On the
    /// way, it reads the identifier of each item of each menu.
    func place(of menu: HeldElement) throws -> LivePlace? {
        var menu = menu.element
        var onTheWay = false
        for _ in 0..<Self.deepestWay {
            let holds = try holdsAboutThisMac(menu)
            onTheWay = onTheWay || holds
            guard let parent = try parent(of: menu) else { return nil }
            switch try role(of: parent) {
            case kAXMenuBarItemRole:
                guard let place = try barPlace(of: parent) else { return nil }
                return LivePlace(barPlace: place, aboutThisMacOnTheWay: onTheWay, aboutThisMacInTopMenu: holds)
            case kAXMenuItemRole:
                guard let up = try self.parent(of: parent), try role(of: up) == kAXMenuRole else { return nil }
                menu = up
            default:
                return nil
            }
        }
        return nil
    }

    func facts(of item: HeldElement) throws -> PressFacts {
        let values = try calls.attributes(item.element, Self.pressedAttributes)
        let facts = ItemFacts(
            title: values[0] as? String, enabled: AccessibilityCalls.bool(values[1]),
            shortcut: ShortcutFacts(
                character: values[2] as? String, keyCode: AccessibilityCalls.int(values[3]),
                glyph: AccessibilityCalls.int(values[4]), mask: AccessibilityCalls.int(values[5])
            )
        )
        return PressFacts(item: facts, hasSubmenu: try calls.menuChild(of: values[6]) != nil)
    }

    func checked(_ item: HeldElement) throws -> CheckedItem {
        let values = try calls.attributes(item.element, Self.checkedAttributes)
        return CheckedItem(
            ItemFacts(
                title: values[0] as? String,
                shortcut: ShortcutFacts(
                    character: values[1] as? String, keyCode: AccessibilityCalls.int(values[2]),
                    glyph: AccessibilityCalls.int(values[3]), mask: AccessibilityCalls.int(values[4])
                )
            )
        )
    }

    /// `AXPress` asks the app to act as if the user chose the item (AXActionConstants.h, `kAXPressAction`). `prepare`
    /// throws before the action when the deadline passed or the engine cancelled the request, so Koine pressed nothing.
    /// After that point, an error means that the app can have acted.
    /// https://developer.apple.com/documentation/applicationservices/1462091-axuielementperformaction
    func press(_ item: HeldElement) throws {
        try calls.prepare(item.element)
        let error = AXUIElementPerformAction(item.element, kAXPressAction as CFString)
        guard error == .success else {
            throw ReadFailure.failed(
                "The press failed with Accessibility error \(error.rawValue). The app can have acted on the item.")
        }
    }

    // MARK: The way up

    private func parent(of element: AXUIElement) throws -> AXUIElement? {
        try calls.attribute(element, kAXParentAttribute).flatMap(AccessibilityCalls.element)
    }

    private func role(of element: AXUIElement) throws -> String? {
        try calls.attribute(element, kAXRoleAttribute) as? String
    }

    /// Whether an item of this menu has the identifier of About This Mac. One call for each item.
    private func holdsAboutThisMac(_ menu: AXUIElement) throws -> Bool {
        for item in try calls.children(menu)
        where try calls.attribute(item, kAXIdentifierAttribute) as? String == aboutThisMacIdentifier {
            return true
        }
        return false
    }

    /// The place of the menu bar item among the children of the live `AXMenuBar` of its app. Nil when the live menu
    /// bar does not list it.
    private func barPlace(of barItem: AXUIElement) throws -> Int? {
        var pid: pid_t = 0
        let error = AXUIElementGetPid(barItem, &pid)
        guard error == .success else { throw calls.failure(error) }
        let app = AXUIElementCreateApplication(pid)
        guard let bar = try calls.attribute(app, kAXMenuBarAttribute).flatMap(AccessibilityCalls.element) else {
            return nil
        }
        return try calls.children(bar).firstIndex { CFEqual($0, barItem) }
    }
}
