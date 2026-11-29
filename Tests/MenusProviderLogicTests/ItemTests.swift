import Testing

@testable import MenusProviderLogic

/// Test material: trees of plain values, as the walk passes them to the logic. An element is a string that names the
/// item, so a test can see which item the provider holds.
enum Tree {
    static func item(
        _ title: String?, enabled: Bool? = true, mark: String? = nil, shortcut: ShortcutFacts = ShortcutFacts(),
        identifier: String? = nil, submenu: [ItemNode<String>]? = nil, element: String? = nil
    ) -> ItemNode<String> {
        let name = element ?? title ?? "untitled"
        return ItemNode(
            facts: ItemFacts(
                title: title, enabled: enabled, markCharacter: mark, shortcut: shortcut, identifier: identifier),
            element: name, submenu: submenu.map { MenuNode(element: "\(name) menu", items: $0) })
    }

    static func separator(_ element: String) -> ItemNode<String> {
        item(nil, enabled: false, element: element)
    }

    static func bar(_ title: String, _ items: [ItemNode<String>]) -> BarNode<String> {
        BarNode(title: title, enabled: true, menu: MenuNode(element: "\(title) menu", items: items))
    }

    /// The Apple menu as the probe found it: About This Mac first, at depth 0, with its identifier.
    static let apple = bar("Apple", [
        item("About This Mac", identifier: "_aboutThisMacRequested:"),
        separator("apple-separator"),
        item("Recent Items", identifier: "_recentItems:", submenu: [item("TextEdit", element: "recent TextEdit")]),
        item("Sleep", identifier: "_sleepRequested:"),
    ])

    static let file = bar("File", [
        item("New", shortcut: ShortcutFacts(character: "N", mask: 0)),
        item("Open Recent", submenu: [item("alpha.txt"), item("beta.txt")]),
        separator("file-separator"),
        item("Import From Device", submenu: []),
    ])
}

/// The fields of an item. The contract is "Items" in docs/specs/app-menus.md.
struct ItemFieldTests {
    static func flat(_ node: ItemNode<String>) -> FlatItem<String> {
        Flattening.item(node, depth: 0, menu: "menu", list: 0)
    }

    @Test func anItemGivesItsTitleItsStateAndItsShortcut() {
        let item = Self.flat(
            Tree.item(
                "Show Path Bar", enabled: false, mark: "✓",
                shortcut: ShortcutFacts(character: "P", keyCode: nil, glyph: nil, mask: 2)))
        #expect(item.title == "Show Path Bar")
        #expect(!item.enabled && item.ticked && !item.separator)
        #expect(item.shortcut == Shortcut(ShortcutFacts(character: "P", mask: 2)))
        #expect(item.shortcut?.character == "P" && item.shortcut?.modifiers == [.command, .option])
        #expect(item.submenu == .none)
    }

    /// An item with no mark gives no value, and Koine reports no other state of the mark.
    @Test func anItemWithNoMarkIsNotTicked() {
        #expect(!Self.flat(Tree.item("Bold", mark: nil)).ticked)
        #expect(!Self.flat(Tree.item("Bold", mark: "")).ticked)
    }

    /// A title the item does not give is empty, and an enabled state it does not give is false.
    @Test func missingFactsGiveAnEmptyTitleAndADisabledItem() {
        let item = Self.flat(Tree.item(nil, enabled: nil, shortcut: ShortcutFacts(character: "K", mask: 0)))
        #expect(item.title == "" && !item.enabled && !item.separator)
    }

    /// Accessibility marks no separator. Koine reports one for an item that has no title, is disabled, and has no
    /// shortcut and no submenu. Finder's row of tag colours has no title but is enabled, so it is no separator.
    @Test func aSeparatorIsAnUntitledDisabledItemWithNoShortcutAndNoSubmenu() {
        #expect(Self.flat(Tree.separator("s")).separator)
        #expect(Self.flat(Tree.item("", enabled: false)).separator)
        #expect(!Self.flat(Tree.item(nil, enabled: true)).separator, "the row of tag colours")
        #expect(!Self.flat(Tree.item(nil, enabled: false, shortcut: ShortcutFacts(keyCode: 123, mask: 0))).separator)
        #expect(!Self.flat(Tree.item(nil, enabled: false, submenu: [])).separator)
        #expect(!Self.flat(Tree.item("Undo", enabled: false)).separator)
    }

    /// A submenu that Accessibility lists with no items is UNKNOWN, never LISTED with no items.
    @Test func anEmptySubmenuIsUnknown() {
        #expect(Self.flat(Tree.item("Recently Closed", submenu: [])).submenu == .unknown)
        #expect(Self.flat(Tree.item("Open Recent", submenu: [Tree.item("a")])).submenu == .listed)
        #expect(Self.flat(Tree.item("New")).submenu == .none)
    }
}

/// The shortcut and its mask. The contract is "Shortcuts" in docs/specs/app-menus.md.
struct ShortcutTests {
    @Test(arguments: [
        (0, [Modifier.command]),
        (1, [.command, .shift]),
        (2, [.command, .option]),
        (4, [.command, .control]),
        (8, []),
        (3, [.command, .shift, .option]),
        (16, [.command, .function]),
        (28, [.control, .function]),
        (31, [.shift, .option, .control, .function]),
    ])
    func theMaskGivesTheModifiers(mask: Int, modifiers: [Modifier]) {
        #expect(Modifier.of(mask: mask) == modifiers)
    }

    /// A mask with any other bit gives null modifiers, because Koine cannot name that modifier. So does a key with no
    /// mask, because Koine cannot tell which modifiers the menu shows.
    @Test(arguments: [32, 64, 33, -1])
    func anUnknownBitGivesNoModifiers(mask: Int) {
        #expect(Modifier.of(mask: mask) == nil)
        #expect(Shortcut(ShortcutFacts(character: "N", mask: mask))?.modifiers == nil)
    }

    @Test func aKeyWithNoMaskGivesNoModifiers() {
        #expect(Shortcut(ShortcutFacts(character: "N", mask: nil))?.modifiers == nil)
    }

    /// The app gives the key as a character, as a key code, or as a glyph with both. Koine reports each part that the
    /// app gives.
    @Test func eachFormOfTheKeyIsAShortcut() {
        let character = Shortcut(ShortcutFacts(character: "N", mask: 0))
        #expect(character?.character == "N" && character?.keyCode == nil && character?.glyph == nil)
        let code = Shortcut(ShortcutFacts(keyCode: 123, mask: 28))
        #expect(code?.character == nil && code?.keyCode == 123 && code?.modifiers == [.control, .function])
        let glyph = Shortcut(ShortcutFacts(character: "\u{1B}", keyCode: 53, glyph: 27, mask: 8))
        #expect(glyph?.glyph == 27 && glyph?.keyCode == 53 && glyph?.modifiers == [])
    }

    /// An item without a key gives no shortcut, whatever its mask. In the probe, such items gave the masks 0 and 8.
    @Test(arguments: [0, 8, nil] as [Int?])
    func anItemWithoutAKeyGivesNoShortcut(mask: Int?) {
        #expect(Shortcut(ShortcutFacts(mask: mask)) == nil)
        #expect(Shortcut(ShortcutFacts(character: "", mask: mask)) == nil, "an empty character is no key")
    }
}

/// The flat list of a menu and the split of the Apple menu. The contract is "The app menu bar", "The Apple menu" and
/// "How Koine recognises the Apple menu" in docs/specs/app-menus.md.
struct SnapshotTests {
    /// Each item comes before the items of its submenu, with a depth one greater.
    @Test func aMenuIsOneFlatListWithDepths() {
        let deep = Tree.bar("Bookmarks", [
            Tree.item("Favourites", submenu: [
                Tree.item("News", submenu: [Tree.item("Daily"), Tree.item("Weekly")]),
                Tree.item("Docs"),
            ]),
            Tree.item("Show All"),
        ])
        let snapshot = Snapshot.of([deep], kind: .appMenuBar)
        #expect(snapshot.status == .read)
        let items = snapshot.menus[0].items
        #expect(items.map(\.title) == ["Favourites", "News", "Daily", "Weekly", "Docs", "Show All"])
        #expect(items.map(\.depth) == [0, 1, 2, 2, 1, 0])
        #expect(items.map(\.submenu) == [.listed, .listed, .none, .none, .none, .none])
        // Each item names the menu that lists it, as the press checks it.
        #expect(items.map(\.menu) == [
            "Bookmarks menu", "Favourites menu", "News menu", "News menu", "Favourites menu", "Bookmarks menu",
        ])
        #expect(snapshot.lists.map { $0.map(\.title) } == [
            ["Favourites", "Show All"], ["News", "Docs"], ["Daily", "Weekly"],
        ])
    }

    /// The read of the app menu bar covers every menu bar item after the first, and the read of the Apple menu covers
    /// the first alone. The first place is never a menu of the app.
    @Test func eachReadCoversItsPlaces() {
        #expect(ReadKind.appMenuBar.covers(0) == 0..<0)
        #expect(ReadKind.appMenuBar.covers(1) == 0..<0)
        #expect(ReadKind.appMenuBar.covers(6) == 1..<6)
        #expect(ReadKind.appleMenu.covers(0) == 0..<0)
        #expect(ReadKind.appleMenu.covers(6) == 0..<1)
    }

    @Test func theAppMenuBarListsTheMenusOfTheAppInOrder() {
        let edit = Tree.bar("Edit", [Tree.item("Undo", enabled: false, shortcut: ShortcutFacts(character: "Z", mask: 0))])
        let snapshot = Snapshot.of([Tree.file, edit], kind: .appMenuBar)
        #expect(snapshot.status == .read)
        #expect(snapshot.menus.map(\.title) == ["File", "Edit"])
        #expect(snapshot.menus[0].items.map(\.title) == ["New", "Open Recent", "alpha.txt", "beta.txt", "", "Import From Device"])
        #expect(snapshot.menus[0].items.last?.submenu == .unknown)
    }

    /// A menu bar that holds the Apple menu alone gives an empty list of menus, not a missing one.
    @Test func aMenuBarWithTheAppleMenuAloneIsAnEmptyList() {
        let snapshot = Snapshot.of([BarNode<String>](), kind: .appMenuBar)
        #expect(snapshot.status == .read && snapshot.menus.isEmpty)
    }

    /// A later menu that holds the identifier of About This Mac, at any depth, stops the read of the app menu bar,
    /// which lists nothing.
    @Test func anAppleMenuInALaterPlaceIsMisplaced() {
        let hidden = Tree.bar("Help", [
            Tree.item("Search"),
            Tree.item("More", submenu: [Tree.item("About", identifier: "_aboutThisMacRequested:")]),
        ])
        for bar in [[Tree.apple], [Tree.file, hidden]] {
            let snapshot = Snapshot.of(bar, kind: .appMenuBar)
            #expect(snapshot.status == .misplacedAppleMenu)
            #expect(snapshot.menus.isEmpty && snapshot.lists.isEmpty)
        }
    }

    /// The read of the Apple menu lists the first menu only when its content names it.
    @Test func theAppleMenuIsReadAloneWhenItsContentNamesIt() {
        let snapshot = Snapshot.of([Tree.apple], kind: .appleMenu)
        #expect(snapshot.status == .read && snapshot.menus.count == 1)
        #expect(snapshot.menus[0].items.map(\.title) == ["About This Mac", "", "Recent Items", "TextEdit", "Sleep"])
        #expect(snapshot.menus[0].items.map(\.depth) == [0, 0, 0, 1, 0])
    }

    @Test func aFirstMenuWithoutAboutThisMacIsNoAppleMenu() {
        #expect(Snapshot.of([Tree.file], kind: .appleMenu).status == .noAppleMenu)
        #expect(Snapshot.of([BarNode<String>](), kind: .appleMenu).status == .noAppleMenu)
        let noMenu = BarNode<String>(title: "Apple", enabled: true, menu: nil)
        #expect(Snapshot.of([noMenu], kind: .appleMenu).status == .noAppleMenu)
        #expect(Snapshot.of([Tree.file], kind: .appleMenu).menus.isEmpty)
    }
}
