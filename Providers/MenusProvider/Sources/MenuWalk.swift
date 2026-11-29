import ApplicationServices
import Foundation

/// The walk of the menu bar of one app (docs/specs/app-menus.md, "Reading"). It reads attributes only and performs no
/// action, so it opens no menu, brings no app to the front and sends no key. The macOS SDK headers of HIServices
/// (AXAttributeConstants.h, AXRoleConstants.h and AXUIElement.h) name each attribute that it reads.
///
/// Every call runs under the one deadline of the read (`AccessibilityCalls`). A failed call fails the whole walk.
struct MenuWalk {
    let calls: AccessibilityCalls

    init(deadline: ReadDeadline) { calls = AccessibilityCalls(deadline: deadline, operation: .read) }

    /// The attributes of one menu item, read in one `AXUIElementCopyMultipleAttributeValues` call, in the order that
    /// `itemNode` takes them.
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
            guard let bar = try calls.attribute(app, kAXMenuBarAttribute).flatMap(AccessibilityCalls.element) else {
                return .success(.noMenuBar)
            }
            let places = try calls.children(bar)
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
        let values = try calls.attributes(element, Self.barAttributes)
        let menu = try calls.menuChild(of: values[2])
        return BarNode(
            title: values[0] as? String, enabled: AccessibilityCalls.bool(values[1]),
            menu: try menu.map { try menuNode($0) }
        )
    }

    private func menuNode(_ menu: AXUIElement) throws -> MenuNode<HeldElement> {
        var items: [ItemNode<HeldElement>] = []
        for item in try calls.children(menu) { items.append(try itemNode(item)) }
        return MenuNode(element: HeldElement(element: menu), items: items)
    }

    private func itemNode(_ element: AXUIElement) throws -> ItemNode<HeldElement> {
        let values = try calls.attributes(element, Self.itemAttributes)
        let facts = ItemFacts(
            title: values[0] as? String, enabled: AccessibilityCalls.bool(values[1]),
            markCharacter: values[2] as? String,
            shortcut: ShortcutFacts(
                character: values[3] as? String, keyCode: AccessibilityCalls.int(values[4]),
                glyph: AccessibilityCalls.int(values[5]), mask: AccessibilityCalls.int(values[6])
            ),
            identifier: values[7] as? String
        )
        let submenu = try calls.menuChild(of: values[8])
        return ItemNode(facts: facts, element: HeldElement(element: element), submenu: try submenu.map { try menuNode($0) })
    }
}
