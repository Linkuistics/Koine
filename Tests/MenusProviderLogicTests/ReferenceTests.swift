import CryptoKit
import Foundation
import Testing

@testable import MenusProviderLogic

/// The item reference, its keyed check digits and the held items. The contract is "Item references" and "Why a
/// reference carries check digits" in docs/specs/app-menus.md.
struct ItemReferenceTests {
    static let process = ProcessIncarnation(pid: 812, startMicroseconds: 1_764_300_000_123_456)

    @Test func aReferenceNamesTheIncarnationTheSessionTheTokenAndTheCheck() throws {
        let reference = ItemReference(process: Self.process, session: 0xAB, token: 42, check: 0x0123_4567_89AB_CDEF)
        let uri = "koine://menus/item/812/1764300000123456/00000000000000ab/42/0123456789abcdef"
        #expect(reference.uri == uri)
        #expect(ItemReference(uri) == reference)
    }

    /// Only a text that the provider produces names an item.
    @Test(arguments: [
        "koine://menus/target/812/1764300000123456",
        "koine://menus/item/812/1764300000123456/00000000000000ab/42",
        "koine://menus/item/812/1764300000123456/00000000000000AB/42/0123456789abcdef",
        "koine://menus/item/812/1764300000123456/ab/42/0123456789abcdef",
        "koine://menus/item/812/1764300000123456/00000000000000ab/042/0123456789abcdef",
        "koine://menus/item/812/1764300000123456/00000000000000ab/0/0123456789abcdef",
        "koine://menus/item/812/1764300000123456/00000000000000ab/42/0123456789abcdef0",
        "koine://menus/item/0812/1764300000123456/00000000000000ab/42/0123456789abcdef",
        "koine://menus/item/812/1764300000123456/00000000000000ab/+42/0123456789abcdef",
        "koine://input/item/812/1764300000123456/00000000000000ab/42/0123456789abcdef",
    ])
    func anyOtherTextIsNoItem(uri: String) {
        #expect(ItemReference(uri) == nil)
    }
}

struct CheckDigitTests {
    static let key = SymmetricKey(data: Data(repeating: 7, count: 32))
    static let process = ItemReferenceTests.process
    static let item = CheckedItem(title: "beta.txt", shortcut: ShortcutFacts())
    static let menu = [
        CheckedItem(title: "alpha.txt", shortcut: ShortcutFacts()), item,
        CheckedItem(title: "Clear Menu", shortcut: ShortcutFacts(character: "K", mask: 1)),
    ]

    static func check(
        key: SymmetricKey = key, session: UInt64 = 1, token: UInt64 = 5, item: CheckedItem = item,
        menu: [CheckedItem] = menu
    ) -> UInt64 {
        CheckDigits.of(key: key, process: process, session: session, token: token, item: item, menu: menu)
    }

    @Test func theSameValuesGiveTheSameCheck() {
        #expect(Self.check() == Self.check())
    }

    /// The key makes the check digits a proof that a read of this run issued them. Another key gives other digits.
    @Test func anotherKeyGivesAnotherCheck() {
        #expect(Self.check(key: SymmetricKey(data: Data(repeating: 8, count: 32))) != Self.check())
    }

    /// The check covers the other parts of the reference.
    @Test func theSessionAndTheTokenAreCovered() {
        #expect(Self.check(session: 2) != Self.check())
        #expect(Self.check(token: 6) != Self.check())
    }

    /// The check covers the title and every raw part of the shortcut of the item, the mask included.
    @Test(arguments: [
        CheckedItem(title: "gamma.txt", shortcut: ShortcutFacts()),
        CheckedItem(title: "beta.txt", shortcut: ShortcutFacts(character: "B")),
        CheckedItem(title: "beta.txt", shortcut: ShortcutFacts(keyCode: 11)),
        CheckedItem(title: "beta.txt", shortcut: ShortcutFacts(glyph: 2)),
        CheckedItem(title: "beta.txt", shortcut: ShortcutFacts(mask: 0)),
    ])
    func eachValueOfTheItemIsCovered(changed: CheckedItem) {
        #expect(Self.check(item: changed) != Self.check())
    }

    /// The check covers every title and shortcut of the menu, in order. A change elsewhere in the menu, an insertion
    /// and a reordering each change it. When TextEdit opened a document, its Open Recent menu grew, and every old
    /// reference into that menu stopped passing.
    @Test func eachTitleAndShortcutOfTheMenuIsCovered() {
        var changed = Self.menu
        changed[2] = CheckedItem(title: "Clear Menu", shortcut: ShortcutFacts(character: "K", mask: 3))
        #expect(Self.check(menu: changed) != Self.check())
        let grown = [CheckedItem(title: "gamma.txt", shortcut: ShortcutFacts())] + Self.menu
        #expect(Self.check(menu: grown) != Self.check())
        #expect(Self.check(menu: Self.menu.reversed()) != Self.check())
    }

    /// Each value carries its length, so moving a character from one title to the next does not give the same check.
    @Test func theBoundaryBetweenTitlesIsCovered() {
        let one = [CheckedItem(title: "ab", shortcut: ShortcutFacts()), CheckedItem(title: "c", shortcut: ShortcutFacts())]
        let two = [CheckedItem(title: "a", shortcut: ShortcutFacts()), CheckedItem(title: "bc", shortcut: ShortcutFacts())]
        #expect(Self.check(menu: one) != Self.check(menu: two))
    }
}

struct ItemRegistryTests {
    static let process = ItemReferenceTests.process

    /// The item reference that a read issued.
    static func parsed(_ ref: String?) throws -> ItemReference {
        let text = try #require(ref, "the item has no reference")
        return try #require(ItemReference(text), "not an item reference: \(text)")
    }

    static func registry(session: UInt64 = 0xC0FFEE, key: UInt8 = 7) -> ItemRegistry<String> {
        ItemRegistry(session: session, key: SymmetricKey(data: Data(repeating: key, count: 32)))
    }

    static func read(_ bar: [BarNode<String>], kind: ReadKind = .appMenuBar) -> Snapshot<String> {
        Snapshot.of(bar, kind: kind)
    }

    /// Each item that is not a separator gets a reference of this process and this run. A separator gets none.
    @Test func eachListedItemGetsAReferenceAndASeparatorGetsNone() throws {
        let registry = Self.registry()
        let refs = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        #expect(refs.count == 1)
        let items = Self.read([Tree.file]).menus[0].items
        #expect(refs[0].count == items.count)
        for (item, ref) in zip(items, refs[0]) {
            #expect((ref == nil) == item.separator, "\(item.title)")
        }
        let reference = try Self.parsed(refs[0][0])
        #expect(reference.process == Self.process && reference.session == 0xC0FFEE)
        #expect(registry.count == items.filter { !$0.separator }.count)
        let held = try #require(registry.entry(reference.token))
        #expect(held.element == "New" && held.menu == "File menu" && held.kind == .appMenuBar)
    }

    /// One element keeps one token across reads. So two reads give it the same reference while the titles and the
    /// shortcuts of its menu stay the same.
    @Test func aSecondReadGivesTheSameReferences() {
        let registry = Self.registry()
        let first = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        let second = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        #expect(first == second)
    }

    /// A change in one menu changes the references into that menu alone. The element keeps its token, so only the
    /// check digits change.
    @Test func aChangeInOneMenuChangesOnlyItsReferences() throws {
        let registry = Self.registry()
        let before = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        let replaced = Tree.bar("File", [
            Tree.item("New", shortcut: ShortcutFacts(character: "N", mask: 0)),
            Tree.item("Open Recent", submenu: [Tree.item("gamma.txt", element: "alpha.txt"), Tree.item("beta.txt")]),
            Tree.separator("file-separator"),
            Tree.item("Import From Device", submenu: []),
        ])
        let after = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([replaced]))
        // New, Open Recent and Import From Device are in the File menu itself, which did not change.
        for index in [0, 1, 5] { #expect(after[0][index] == before[0][index]) }
        // alpha.txt and beta.txt are in Open Recent, where alpha.txt became gamma.txt at the same element.
        for index in [2, 3] {
            #expect(after[0][index] != before[0][index])
            let old = try Self.parsed(before[0][index])
            let new = try Self.parsed(after[0][index])
            #expect(old.token == new.token && old.check != new.check)
        }
    }

    /// A new run makes a new session and a new key, so it gives other references and holds nothing of the old run.
    @Test func anotherRunGivesOtherReferences() throws {
        let first = Self.registry().issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        let other = Self.registry(session: 1, key: 9)
        let second = other.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        #expect(first != second)
        let old = try Self.parsed(first[0][0])
        #expect(old.session != other.session)
    }

    /// Two runs with the same session but other keys give other check digits: the key, not the session, proves the
    /// reference.
    @Test func theKeyAloneSeparatesTwoRuns() {
        let one = Self.registry(key: 1).issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        let two = Self.registry(key: 2).issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        #expect(one != two)
    }

    /// After a read of the app menu bar, the provider keeps only the elements that this read listed for that process.
    /// The elements of the Apple menu stay, because another read holds them.
    @Test func aReadKeepsOnlyTheElementsThatItListed() throws {
        let registry = Self.registry()
        let apple = registry.issue(process: Self.process, kind: .appleMenu, snapshot: Self.read([Tree.apple], kind: .appleMenu))
        let first = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        let shorter = Tree.bar("File", [Tree.item("New", shortcut: ShortcutFacts(character: "N", mask: 0))])
        _ = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([shorter]))
        let dropped = try Self.parsed(first[0][1])
        #expect(registry.entry(dropped.token) == nil, "Open Recent is no longer listed")
        let kept = try Self.parsed(first[0][0])
        #expect(registry.entry(kept.token)?.element == "New")
        let about = try Self.parsed(apple[0][0])
        #expect(registry.entry(about.token)?.kind == .appleMenu)
    }

    /// A read that lists nothing, such as a misplaced Apple menu, leaves that process and kind with no held element.
    @Test func aReadThatListsNothingHoldsNothing() {
        let registry = Self.registry()
        _ = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        let refs = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file, Tree.apple]))
        #expect(refs.isEmpty)
        #expect(registry.count == 0)
    }

    /// When a process ends, the provider drops its elements. The elements of two processes are never equal under
    /// `CFEqual`, so the other process has elements of its own here.
    @Test func anEndedProcessLosesItsElements() throws {
        let registry = Self.registry()
        let other = ProcessIncarnation(pid: 900, startMicroseconds: 1)
        let kept = registry.issue(process: Self.process, kind: .appMenuBar, snapshot: Self.read([Tree.file]))
        let edit = Tree.bar("Edit", [Tree.item("Undo", element: "900 Undo"), Tree.item("Redo", element: "900 Redo")])
        _ = registry.issue(process: other, kind: .appMenuBar, snapshot: Self.read([edit]))
        let before = registry.count
        registry.sweep { $0 != other }
        #expect(registry.count == before - 2)
        #expect(registry.entry(try Self.parsed(kept[0][0]).token)?.element == "New")
    }
}
