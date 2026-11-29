import CryptoKit
import Foundation
import Testing

@testable import MenusProviderLogic

/// The live menus of one app as plain values, in place of Accessibility. It starts as the menu bar that a read saw,
/// and a test changes it before a press. It records each call, and each press.
final class LiveMenus: PressSystem {
    typealias Element = String

    var lists: [String: [String]] = [:]
    var facts: [String: ItemFacts] = [:]
    var submenus: Set<String> = []
    var places: [String: LivePlace] = [:]
    /// When set, every call before the press throws it.
    var failure: ReadFailure?
    /// When set, the press throws it.
    var pressFailure: ReadFailure?
    private(set) var calls: [String] = []
    private(set) var pressed: [String] = []

    /// The live state of a whole menu bar, from place 0.
    init(_ bar: [BarNode<String>]) {
        for (place, node) in bar.enumerated() {
            guard let menu = node.menu else { continue }
            record(menu, place: place, top: menu.holdsDirectly, above: false)
        }
    }

    private func record(_ menu: MenuNode<String>, place: Int, top: Bool, above: Bool) {
        let onTheWay = above || menu.holdsDirectly
        lists[menu.element] = menu.items.map(\.element)
        places[menu.element] = LivePlace(barPlace: place, aboutThisMacOnTheWay: onTheWay, aboutThisMacInTopMenu: top)
        for item in menu.items {
            facts[item.element] = item.facts
            if let submenu = item.submenu {
                submenus.insert(item.element)
                record(submenu, place: place, top: top, above: onTheWay)
            }
        }
    }

    private func call(_ name: String) throws {
        calls.append(name)
        if let failure { throw failure }
    }

    func items(of menu: String) throws -> [String] {
        try call("items \(menu)")
        return lists[menu] ?? []
    }

    func place(of menu: String) throws -> LivePlace? {
        try call("place \(menu)")
        return places[menu]
    }

    func facts(of item: String) throws -> PressFacts {
        try call("facts \(item)")
        return PressFacts(item: facts[item] ?? ItemFacts(), hasSubmenu: submenus.contains(item))
    }

    func checked(_ item: String) throws -> CheckedItem {
        try call("checked \(item)")
        return CheckedItem(facts[item] ?? ItemFacts())
    }

    func press(_ item: String) throws {
        calls.append("press \(item)")
        if let pressFailure { throw pressFailure }
        pressed.append(item)
    }
}

extension MenuNode {
    /// Whether an item of this menu itself, not of a submenu, has the identifier of About This Mac.
    var holdsDirectly: Bool { items.contains { $0.facts.identifier == aboutThisMacIdentifier } }
}

/// The decision to press or refuse after a fresh read, and the order of the steps of a press. The contract is "The
/// check before a press", "Pressing an item of the app" and "Pressing an item of the Apple menu" in
/// docs/specs/app-menus.md.
struct PressTests {
    static let process = ItemReferenceTests.process
    static let koine = KoineIdentity(pid: 99, bundleIdentifier: "dev.antony.Koine")

    /// The menu bar as Accessibility lists it: the Apple menu first, then the File menu.
    static let bar = [Tree.apple, Tree.file]

    /// A run that read both menus of `bar`, with the references that each read issued, by title.
    struct Run {
        let registry = ItemRegistryTests.registry()
        var app: [String: String] = [:]
        var apple: [String: String] = [:]

        init(bar: [BarNode<String>] = PressTests.bar) {
            for kind in [ReadKind.appMenuBar, .appleMenu] {
                let snapshot = Snapshot.of(Array(bar[kind.covers(bar.count)]), kind: kind)
                let refs = registry.issue(process: PressTests.process, kind: kind, snapshot: snapshot)
                for (menu, refs) in zip(snapshot.menus, refs) {
                    for (item, ref) in zip(menu.items, refs) {
                        guard let ref else { continue }
                        if kind == .appMenuBar { app[item.title] = ref } else { apple[item.title] = ref }
                    }
                }
            }
        }

        func press(
            _ ref: String, kind: ReadKind = .appMenuBar, live: LiveMenus, consent: Bool = true,
            isLive: Bool = true
        ) -> Result<PressOutcome, ReadFailure> {
            MenuPress.perform(
                reference: ref, kind: kind, koine: PressTests.koine, consent: { consent }, registry: registry,
                isLive: { _ in isLive }, system: live
            )
        }
    }

    static func outcome(_ result: Result<PressOutcome, ReadFailure>) -> PressOutcome? {
        if case .success(let outcome) = result { return outcome }
        return nil
    }

    static func isUnavailable(_ result: Result<PressOutcome, ReadFailure>) -> Bool {
        if case .failure(.unavailable) = result { return true }
        return false
    }

    // MARK: Presses

    /// An item that the live menu still lists, unchanged and enabled, in its place, is pressed once.
    @Test func anUnchangedEnabledItemIsPressed() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        let result = run.press(try #require(run.app["New"]), live: live)
        #expect(Self.outcome(result) == .pressed)
        #expect(live.pressed == ["New"])
    }

    /// The press of the Apple menu presses an item that a read of the Apple menu listed, under the same check.
    @Test func theApplePressPressesAnItemOfTheAppleMenu() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        let result = run.press(try #require(run.apple["About This Mac"]), kind: .appleMenu, live: live)
        #expect(Self.outcome(result) == .pressed)
        #expect(live.pressed == ["About This Mac"])
    }

    /// A press reads the menu, the way up, the item and each other item of its menu, once each, and then presses.
    @Test func aPressReadsEachItemOfTheMenuOnceBeforeItPresses() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        _ = run.press(try #require(run.app["beta.txt"]), live: live)
        #expect(live.calls == [
            "items Open Recent menu", "place Open Recent menu", "facts beta.txt", "checked alpha.txt",
            "press beta.txt",
        ])
    }

    // MARK: Refusals before the search for a held element

    @Test func withoutConsentThePressAsksNothing() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        #expect(run.press(try #require(run.app["New"]), live: live, consent: false) == .failure(.permission))
        #expect(live.calls.isEmpty)
    }

    /// Only an item reference names an item. A target reference and a malformed text are unavailable.
    @Test(arguments: [
        "koine://menus/target/812/1764300000123456",
        "koine://menus/item/812/1764300000123456/0000000000c0ffee/1",
        "koine://input/target/812/1764300000123456",
    ])
    func anyOtherReferenceIsUnavailable(uri: String) {
        let live = LiveMenus(Self.bar)
        #expect(Self.isUnavailable(Run().press(uri, live: live)))
        #expect(live.calls.isEmpty)
    }

    /// A reference that names the Koine process is refused before the search for a held element. So the refusal holds
    /// for a reference that a client builds, which names no held element.
    @Test(arguments: [ReadKind.appMenuBar, .appleMenu])
    func aReferenceToKoineIsProtectedBeforeTheSearch(kind: ReadKind) {
        let built = ItemReference(
            process: ProcessIncarnation(pid: Self.koine.pid, startMicroseconds: 1), session: 1, token: 1, check: 1)
        let live = LiveMenus(Self.bar)
        let result = Run().press(built.uri, kind: kind, live: live, isLive: false)
        #expect(Self.outcome(result) == .protectedTarget)
        #expect(live.calls.isEmpty)
    }

    /// A reference from another run, for no held token, or for another process names no held element.
    @Test func aReferenceThatNamesNoHeldElementIsUnavailable() throws {
        let run = Run()
        let held = try ItemRegistryTests.parsed(run.app["New"])
        let other = ProcessIncarnation(pid: 813, startMicroseconds: held.process.startMicroseconds)
        for reference in [
            ItemReference(process: held.process, session: held.session + 1, token: held.token, check: held.check),
            ItemReference(process: held.process, session: held.session, token: 9_999, check: held.check),
            ItemReference(process: other, session: held.session, token: held.token, check: held.check),
        ] {
            let live = LiveMenus(Self.bar)
            #expect(Self.isUnavailable(run.press(reference.uri, live: live)), "\(reference.uri)")
            #expect(live.calls.isEmpty)
        }
    }

    /// An item of the other operation, by the read that listed it, is refused before Koine looks at the app.
    @Test func anItemOfTheOtherReadIsTheOtherOperation() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        let apple = run.press(try #require(run.apple["Sleep"]), kind: .appMenuBar, live: live)
        #expect(Self.outcome(apple) == .otherOperation)
        let app = run.press(try #require(run.app["New"]), kind: .appleMenu, live: live)
        #expect(Self.outcome(app) == .otherOperation)
        #expect(live.calls.isEmpty)
    }

    @Test func anEndedProcessIsUnavailable() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        #expect(Self.isUnavailable(run.press(try #require(run.app["New"]), live: live, isLive: false)))
        #expect(live.calls.isEmpty)
    }

    // MARK: Refusals after a fresh read

    /// When the menu no longer lists the held element, the press is unavailable.
    @Test func anItemThatItsMenuNoLongerListsIsUnavailable() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.lists["File menu"] = ["Open Recent", "file-separator", "Import From Device"]
        #expect(Self.isUnavailable(run.press(try #require(run.app["New"]), live: live)))
        #expect(live.pressed.isEmpty)
    }

    /// An app item whose live place moved under the first menu bar item, or under a menu that holds the identifier of
    /// About This Mac, is an item of the Apple menu now.
    @Test func anAppItemThatMovedUnderTheAppleMenuIsRefused() throws {
        let run = Run()
        for place in [
            LivePlace(barPlace: 0, aboutThisMacOnTheWay: false, aboutThisMacInTopMenu: false),
            LivePlace(barPlace: 1, aboutThisMacOnTheWay: true, aboutThisMacInTopMenu: false),
            LivePlace(barPlace: 1, aboutThisMacOnTheWay: true, aboutThisMacInTopMenu: true),
        ] {
            let live = LiveMenus(Self.bar)
            live.places["Open Recent menu"] = place
            let result = run.press(try #require(run.app["alpha.txt"]), live: live)
            #expect(Self.outcome(result) == .otherOperation, "\(place)")
            #expect(Self.outcome(result)?.value(pressing: .appMenuBar) == "APPLE_MENU_ITEM")
            #expect(live.pressed.isEmpty)
        }
    }

    /// An Apple menu item whose live place is under a later menu bar item, or under a first menu without the
    /// identifier of About This Mac, is not in the Apple menu now.
    @Test func anAppleItemThatLeftTheAppleMenuIsRefused() throws {
        let run = Run()
        for place in [
            LivePlace(barPlace: 1, aboutThisMacOnTheWay: true, aboutThisMacInTopMenu: true),
            LivePlace(barPlace: 0, aboutThisMacOnTheWay: false, aboutThisMacInTopMenu: false),
        ] {
            let live = LiveMenus(Self.bar)
            live.places["Recent Items menu"] = place
            let result = run.press(try #require(run.apple["TextEdit"]), kind: .appleMenu, live: live)
            #expect(Self.outcome(result) == .otherOperation, "\(place)")
            #expect(Self.outcome(result)?.value(pressing: .appleMenu) == "APP_MENU_ITEM")
            #expect(live.pressed.isEmpty)
        }
    }

    /// The live place decides before the check digits: an Apple menu that macOS moved to a later place, with its items
    /// unchanged, still never passes the press of app items.
    @Test func theLivePlaceDecidesBeforeTheCheckDigits() throws {
        let run = Run()
        let live = LiveMenus([Tree.file, Tree.apple])
        let result = run.press(try #require(run.apple["Sleep"]), kind: .appleMenu, live: live)
        #expect(Self.outcome(result) == .otherOperation)
        #expect(!live.calls.contains { $0.hasPrefix("facts") })
    }

    /// When the way up from the menu does not reach the live menu bar, the press is unavailable.
    @Test func aWayThatCannotBeFollowedIsUnavailable() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.places.removeValue(forKey: "File menu")
        #expect(Self.isUnavailable(run.press(try #require(run.app["New"]), live: live)))
        #expect(live.pressed.isEmpty)
    }

    /// A changed title or shortcut of the item refuses with CHANGED. So does the replaced Open Recent entry, which the
    /// held element now names.
    @Test(arguments: [
        ItemFacts(title: "New Window", enabled: true, shortcut: ShortcutFacts(character: "N", mask: 0)),
        ItemFacts(title: "New", enabled: true, shortcut: ShortcutFacts(character: "N", mask: 1)),
        ItemFacts(title: "New", enabled: true, shortcut: ShortcutFacts(character: "M", mask: 0)),
        ItemFacts(title: "New", enabled: true),
    ])
    func aChangedItemIsChanged(now: ItemFacts) throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.facts["New"] = now
        #expect(Self.outcome(run.press(try #require(run.app["New"]), live: live)) == .changed)
        #expect(live.pressed.isEmpty)
    }

    @Test func theReplacedOpenRecentEntryIsChanged() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.facts["alpha.txt"] = ItemFacts(title: "gamma.txt", enabled: true)
        #expect(Self.outcome(run.press(try #require(run.app["alpha.txt"]), live: live)) == .changed)
        #expect(live.pressed.isEmpty)
    }

    /// A change elsewhere in the menu refuses too: another title, another shortcut, an insertion, a removal or a
    /// reordering. The client reads again.
    @Test func aChangeElsewhereInTheMenuIsChanged() throws {
        let run = Run()
        let changes: [(String, (LiveMenus) -> Void)] = [
            ("another title", { $0.facts["Import From Device"] = ItemFacts(title: "Import", enabled: true) }),
            ("another shortcut", { $0.facts["Open Recent"] = ItemFacts(title: "Open Recent", enabled: true,
                shortcut: ShortcutFacts(character: "O", mask: 0)) }),
            ("an insertion", {
                $0.lists["File menu"]?.insert("Close", at: 1)
                $0.facts["Close"] = ItemFacts(title: "Close", enabled: true)
            }),
            ("a removal", { $0.lists["File menu"]?.removeLast() }),
            ("a reordering", { $0.lists["File menu"]?.swapAt(1, 3) }),
        ]
        for (change, apply) in changes {
            let live = LiveMenus(Self.bar)
            apply(live)
            #expect(Self.outcome(run.press(try #require(run.app["New"]), live: live)) == .changed, "\(change)")
            #expect(live.pressed.isEmpty, "\(change)")
        }
    }

    /// A change in another menu does not refuse: the check covers the menu that lists the item.
    @Test func aChangeInAnotherMenuDoesNotRefuse() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.facts["alpha.txt"] = ItemFacts(title: "gamma.txt", enabled: true)
        #expect(Self.outcome(run.press(try #require(run.app["New"]), live: live)) == .pressed)
    }

    /// Check digits that a client built or edited do not pass: the client does not hold the key of the run.
    @Test func checkDigitsThatAClientBuiltAreChanged() throws {
        let run = Run()
        let held = try ItemRegistryTests.parsed(run.app["New"])
        let otherKey = CheckDigits.of(
            key: SymmetricKey(data: Data(repeating: 1, count: 32)), process: held.process, session: held.session,
            token: held.token, item: CheckedItem(title: "New", shortcut: ShortcutFacts(character: "N", mask: 0)),
            menu: Snapshot.of([Tree.file], kind: .appMenuBar).lists[0])
        for check in [held.check ^ 1, otherKey, 0] {
            let built = ItemReference(process: held.process, session: held.session, token: held.token, check: check)
            let live = LiveMenus(Self.bar)
            #expect(Self.outcome(run.press(built.uri, live: live)) == .changed)
            #expect(live.pressed.isEmpty)
        }
    }

    /// A reference that a read issued for one element does not pass for another element of the same menu, even with
    /// the check digits of a real read.
    @Test func checkDigitsOfOneItemDoNotPassForAnother() throws {
        let run = Run()
        let new = try ItemRegistryTests.parsed(run.app["New"])
        let other = try ItemRegistryTests.parsed(run.app["Open Recent"])
        let swapped = ItemReference(process: new.process, session: new.session, token: other.token, check: new.check)
        let live = LiveMenus(Self.bar)
        #expect(Self.outcome(run.press(swapped.uri, live: live)) == .changed)
        #expect(live.pressed.isEmpty)
    }

    /// An item with a submenu is refused, whether Koine knows the items of that submenu or not.
    @Test(arguments: ["Open Recent", "Import From Device"])
    func anItemWithASubmenuIsRefused(title: String) throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        #expect(Self.outcome(run.press(try #require(run.app[title]), live: live)) == .hasSubmenu)
        #expect(live.pressed.isEmpty)
    }

    /// A disabled item is refused. An item that gives no enabled state counts as disabled.
    @Test(arguments: [false, nil] as [Bool?])
    func aDisabledItemIsRefused(enabled: Bool?) throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.facts["New"] = ItemFacts(title: "New", enabled: enabled, shortcut: ShortcutFacts(character: "N", mask: 0))
        #expect(Self.outcome(run.press(try #require(run.app["New"]), live: live)) == .disabled)
        #expect(live.pressed.isEmpty)
    }

    /// A changed item needs a fresh read, so CHANGED comes before HAS_SUBMENU and DISABLED.
    @Test func changedComesBeforeASubmenuAndADisabledItem() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.facts["New"] = ItemFacts(title: "New Window", enabled: false)
        live.facts["Open Recent"] = ItemFacts(title: "Open Recent Files", enabled: true)
        #expect(Self.outcome(run.press(try #require(run.app["New"]), live: live)) == .changed)
        #expect(Self.outcome(run.press(try #require(run.app["Open Recent"]), live: live)) == .changed)
        #expect(live.pressed.isEmpty)
    }

    // MARK: Failures

    /// A call that fails, a passed deadline or a cancelled request before the press fails it, and Koine pressed
    /// nothing.
    @Test func aFailedCheckPressesNothing() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.failure = .failed("The check before the press did not finish within 4 s, so Koine pressed nothing.")
        #expect(run.press(try #require(run.app["New"]), live: live) == .failure(live.failure!))
        #expect(live.pressed.isEmpty)
        #expect(!live.calls.contains { $0.hasPrefix("press") })
    }

    /// An error at the press itself fails the press, because the app can have acted.
    @Test func anErrorAtThePressFails() throws {
        let run = Run()
        let live = LiveMenus(Self.bar)
        live.pressFailure = .failed("The press failed.")
        #expect(run.press(try #require(run.app["New"]), live: live) == .failure(.failed("The press failed.")))
    }

    // MARK: Outcomes

    @Test func eachOutcomeHasItsServedValue() {
        let pairs: [(PressOutcome, String, String)] = [
            (.pressed, "PRESSED", "PRESSED"), (.changed, "CHANGED", "CHANGED"),
            (.hasSubmenu, "HAS_SUBMENU", "HAS_SUBMENU"), (.disabled, "DISABLED", "DISABLED"),
            (.otherOperation, "APPLE_MENU_ITEM", "APP_MENU_ITEM"),
            (.protectedTarget, "PROTECTED_TARGET", "PROTECTED_TARGET"),
        ]
        for (outcome, app, apple) in pairs {
            #expect(outcome.value(pressing: .appMenuBar) == app)
            #expect(outcome.value(pressing: .appleMenu) == apple)
        }
    }
}
