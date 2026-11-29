/// The items of a menu as a read serves them (docs/specs/app-menus.md, "Items", "Shortcuts" and "Unknown
/// submenus"). The provider walks the Accessibility tree and passes each item here as plain facts. Nothing here reads
/// the system. `Element` is the held Accessibility element in the provider, and any plain value in a test.

/// The shortcut of an item, as the app gives it to Accessibility: `AXMenuItemCmdChar`, `AXMenuItemCmdVirtualKey`,
/// `AXMenuItemCmdGlyph` and `AXMenuItemCmdModifiers`. Each part is nil when the app gives no value. The check digits
/// cover these raw values, the raw mask included.
struct ShortcutFacts: Equatable, Hashable, Sendable {
    var character: String?
    var keyCode: Int?
    var glyph: Int?
    var mask: Int?

    init(character: String? = nil, keyCode: Int? = nil, glyph: Int? = nil, mask: Int? = nil) {
        // The app gives a character, a key code, or a glyph with both. An empty character is no character.
        self.character = character?.isEmpty == true ? nil : character
        self.keyCode = keyCode
        self.glyph = glyph
        self.mask = mask
    }

    /// Whether the item gives a key. An item without a key gives no shortcut, whatever its mask.
    var hasKey: Bool { character != nil || keyCode != nil || glyph != nil }
}

/// The facts of one item, from one `AXUIElementCopyMultipleAttributeValues` call. Each fact is nil when the app gives
/// no value.
struct ItemFacts: Equatable, Sendable {
    var title: String?
    var enabled: Bool?
    var markCharacter: String?
    var shortcut: ShortcutFacts
    var identifier: String?

    init(
        title: String? = nil, enabled: Bool? = nil, markCharacter: String? = nil,
        shortcut: ShortcutFacts = ShortcutFacts(), identifier: String? = nil
    ) {
        self.title = title
        self.enabled = enabled
        self.markCharacter = markCharacter
        self.shortcut = shortcut
        self.identifier = identifier
    }
}

/// One item as the walk found it, with its submenu. `submenu` is nil when the item has no `AXMenu` child, and an
/// empty list when Accessibility lists the submenu with no items.
struct ItemNode<Element>: Sendable where Element: Sendable {
    var facts: ItemFacts
    var element: Element
    var submenu: MenuNode<Element>?
}

/// One menu as the walk found it: the `AXMenu` element and its items in order.
struct MenuNode<Element>: Sendable where Element: Sendable {
    var element: Element
    var items: [ItemNode<Element>]
}

/// One menu bar item as the walk found it: its title, its enabled state and the `AXMenu` under it. `menu` is nil when
/// the menu bar item has no `AXMenu` child.
struct BarNode<Element>: Sendable where Element: Sendable {
    var title: String?
    var enabled: Bool?
    var menu: MenuNode<Element>?
}

/// The values of `MenusSubmenu`.
enum SubmenuState: String, Equatable, Sendable {
    case none = "NONE"
    case listed = "LISTED"
    case unknown = "UNKNOWN"

    /// An item with no submenu is `NONE`. A submenu that Accessibility lists with no items is `UNKNOWN`, because Koine
    /// cannot tell an empty submenu from one that the app fills only when it opens.
    init(_ submenu: MenuNode<some Sendable>?) {
        guard let submenu else { self = .none; return }
        self = submenu.items.isEmpty ? .unknown : .listed
    }
}

/// The values of `MenusModifier`, in the order that a list of modifiers gives them.
enum Modifier: String, CaseIterable, Equatable, Sendable {
    case command = "COMMAND"
    case shift = "SHIFT"
    case option = "OPTION"
    case control = "CONTROL"
    case function = "FUNCTION"

    /// The modifiers of an `AXMenuItemCmdModifiers` mask. The SDK header AXAttributeConstants.h names four bits:
    /// Shift (1), Option (2), Control (4), and no Command (8). So a mask of 0 means Command alone. The probe saw bit 16
    /// on the shortcuts that use the Globe key (docs/verification/app-menus-vm.md), and Koine reports it as
    /// `FUNCTION`. Nil for a mask with any other bit, because Koine cannot name that modifier, and nil when the app
    /// gives no mask, because Koine cannot tell which modifiers the menu shows.
    static func of(mask: Int?) -> [Modifier]? {
        guard let mask, mask >= 0, mask & ~0b11111 == 0 else { return nil }
        var modifiers: [Modifier] = []
        if mask & 8 == 0 { modifiers.append(.command) }
        if mask & 1 != 0 { modifiers.append(.shift) }
        if mask & 2 != 0 { modifiers.append(.option) }
        if mask & 4 != 0 { modifiers.append(.control) }
        if mask & 16 != 0 { modifiers.append(.function) }
        return modifiers
    }
}

/// A shortcut as `MenusShortcut` serves it.
struct Shortcut: Equatable, Sendable {
    let character: String?
    let keyCode: Int?
    let glyph: Int?
    let modifiers: [Modifier]?

    /// Nil when the item gives no key.
    init?(_ facts: ShortcutFacts) {
        guard facts.hasKey else { return nil }
        character = facts.character
        keyCode = facts.keyCode
        glyph = facts.glyph
        modifiers = Modifier.of(mask: facts.mask)
    }
}

/// The identifier of About This Mac. Each item of the Apple menu has a selector name of the system as its identifier,
/// and this one names the Apple menu by its content.
let aboutThisMacIdentifier = "_aboutThisMacRequested:"

extension MenuNode {
    /// Whether this menu holds the identifier of About This Mac, at any depth.
    var holdsAboutThisMac: Bool {
        items.contains { $0.facts.identifier == aboutThisMacIdentifier || $0.submenu?.holdsAboutThisMac == true }
    }
}

/// One item of a flat list, as `MenusItem` serves it, with what the provider needs to hold it.
struct FlatItem<Element>: Sendable where Element: Sendable {
    let depth: Int
    let title: String
    let separator: Bool
    let enabled: Bool
    let ticked: Bool
    let shortcut: Shortcut?
    let submenu: SubmenuState
    /// The raw values that the check digits cover for this item.
    let checked: CheckedItem
    let element: Element
    /// The `AXMenu` element that lists the item.
    let menu: Element
    /// The index of the menu that lists the item, in `FlatMenus.lists`.
    let list: Int
}

/// The title and the raw shortcut of one item, as the check digits cover them.
struct CheckedItem: Equatable, Hashable, Sendable {
    let title: String
    let shortcut: ShortcutFacts

    init(title: String, shortcut: ShortcutFacts) {
        self.title = title
        self.shortcut = shortcut
    }

    /// The values of an item as a read and a press both take them. A title that the item does not give is empty.
    init(_ facts: ItemFacts) { self.init(title: facts.title ?? "", shortcut: facts.shortcut) }
}

/// One menu of the app menu bar as `MenusMenu` serves it.
struct FlatMenu<Element>: Sendable where Element: Sendable {
    let title: String
    let enabled: Bool
    let items: [FlatItem<Element>]
}

enum Flattening {
    /// The served item of one node, at its depth. Koine reports a separator for an item that has no title, is
    /// disabled, and has no shortcut and no submenu, because Accessibility marks no separator.
    static func item<Element>(_ node: ItemNode<Element>, depth: Int, menu: Element, list: Int) -> FlatItem<Element> {
        let facts = node.facts
        let title = facts.title ?? ""
        let enabled = facts.enabled ?? false
        let shortcut = Shortcut(facts.shortcut)
        let submenu = SubmenuState(node.submenu)
        return FlatItem(
            depth: depth, title: title,
            separator: title.isEmpty && !enabled && shortcut == nil && submenu == .none,
            enabled: enabled, ticked: facts.markCharacter?.isEmpty == false, shortcut: shortcut, submenu: submenu,
            checked: CheckedItem(facts), element: node.element, menu: menu,
            list: list
        )
    }

    /// Every item of a menu and of its submenus in one list. Each item comes before the items of its submenu, with a
    /// depth one greater. `lists` gains the checked values of each menu on the way, in order, as the check digits
    /// cover them.
    static func items<Element>(of menu: MenuNode<Element>, depth: Int = 0, lists: inout [[CheckedItem]])
        -> [FlatItem<Element>]
    {
        let list = lists.count
        lists.append([])
        var flat: [FlatItem<Element>] = []
        for node in menu.items {
            let item = item(node, depth: depth, menu: menu.element, list: list)
            lists[list].append(item.checked)
            flat.append(item)
            if let submenu = node.submenu { flat += items(of: submenu, depth: depth + 1, lists: &lists) }
        }
        return flat
    }
}

/// The values of `MenusAppMenuBarStatus` and `MenusAppleMenuStatus`, together.
enum ReadStatus: String, Equatable, Sendable {
    case read = "READ"
    case noMenuBar = "NO_MENU_BAR"
    case misplacedAppleMenu = "MISPLACED_APPLE_MENU"
    case noAppleMenu = "NO_APPLE_MENU"
    case protectedTarget = "PROTECTED_TARGET"
}

/// Which read a walk serves. The first menu bar item is the place of the Apple menu.
enum ReadKind: Equatable, Hashable, Sendable {
    /// The read of the app menu bar covers every menu bar item after the first.
    case appMenuBar
    /// The read of the Apple menu covers the first menu bar item alone.
    case appleMenu

    /// The places among the menu bar items that the read walks.
    func covers(_ count: Int) -> Range<Int> {
        switch self {
        case .appMenuBar: count > 1 ? 1..<count : 0..<0
        case .appleMenu: 0..<min(count, 1)
        }
    }
}

/// What one completed walk gives a read, before the provider holds an item.
struct Snapshot<Element>: Sendable where Element: Sendable {
    let status: ReadStatus
    /// The menus of the app, or the Apple menu as one menu. Empty unless the status is `READ`.
    let menus: [FlatMenu<Element>]
    /// The checked values of every menu in the walk, by `FlatItem.list`.
    let lists: [[CheckedItem]]

    static func refused(_ status: ReadStatus) -> Snapshot { Snapshot(status: status, menus: [], lists: []) }

    /// The read from the menu bar items that the walk covered (`ReadKind.covers`), in their order. Koine uses two
    /// signals, the place and the content. The read of the app menu bar never lists the first menu bar item, and it
    /// lists nothing when a later menu holds the identifier of About This Mac. The read of the Apple menu lists the
    /// first menu only when that menu holds the identifier.
    static func of(_ bar: [BarNode<Element>], kind: ReadKind) -> Snapshot {
        switch kind {
        case .appMenuBar:
            if bar.contains(where: { $0.menu?.holdsAboutThisMac == true }) { return .refused(.misplacedAppleMenu) }
            var lists: [[CheckedItem]] = []
            let menus = bar.map { node in
                FlatMenu(
                    title: node.title ?? "", enabled: node.enabled ?? false,
                    items: node.menu.map { Flattening.items(of: $0, lists: &lists) } ?? []
                )
            }
            return Snapshot(status: .read, menus: menus, lists: lists)
        case .appleMenu:
            guard let first = bar.first, let menu = first.menu, menu.holdsAboutThisMac else {
                return .refused(.noAppleMenu)
            }
            var lists: [[CheckedItem]] = []
            let items = Flattening.items(of: menu, lists: &lists)
            return Snapshot(
                status: .read, menus: [FlatMenu(title: first.title ?? "", enabled: first.enabled ?? false, items: items)],
                lists: lists
            )
        }
    }
}
