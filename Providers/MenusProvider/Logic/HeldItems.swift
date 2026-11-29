import CryptoKit
import Foundation

/// The elements that the provider holds for the items that its reads listed (docs/specs/app-menus.md, "Item
/// references"). `Element` is the held Accessibility element in the provider, compared by `CFEqual` through its
/// `Hashable` conformance, and any plain value in a test.
///
/// One element keeps one token across reads, so two reads give it the same reference while the titles and the
/// shortcuts of its menu stay the same. After a read, the provider keeps only the elements that this read listed for
/// that process and that kind of read. When a process ends, the provider drops its elements.
struct HeldItems<Element: Hashable & Sendable>: Sendable {
    /// One held item: the element, the menu that lists it, and the read that found it.
    struct Entry: Equatable, Sendable {
        let token: UInt64
        let process: ProcessIncarnation
        let kind: ReadKind
        let element: Element
        let menu: Element
    }

    private var nextToken: UInt64 = 1
    private var entries: [UInt64: Entry] = [:]
    private var tokens: [Element: UInt64] = [:]

    func entry(_ token: UInt64) -> Entry? { entries[token] }

    var count: Int { entries.count }

    /// Every process with a held element.
    var processes: Set<ProcessIncarnation> { Set(entries.values.map(\.process)) }

    /// Holds exactly `listed` for this process and this kind of read, and returns the token of each, in order. An
    /// element that this process already holds keeps its token. Every other element of this process and kind is
    /// dropped.
    mutating func replace(
        process: ProcessIncarnation, kind: ReadKind, with listed: [(element: Element, menu: Element)]
    ) -> [UInt64] {
        var kept: Set<UInt64> = []
        var issued: [UInt64] = []
        for (element, menu) in listed {
            let token: UInt64
            if let known = tokens[element], let entry = entries[known], entry.process == process {
                token = known
            } else {
                if let known = tokens[element] { remove(known) }
                token = nextToken
                nextToken += 1
            }
            entries[token] = Entry(token: token, process: process, kind: kind, element: element, menu: menu)
            tokens[element] = token
            kept.insert(token)
            issued.append(token)
        }
        for (token, entry) in entries where entry.process == process && entry.kind == kind && !kept.contains(token) {
            remove(token)
        }
        return issued
    }

    /// Drops every element of a process that ended.
    mutating func drop(_ process: ProcessIncarnation) {
        for (token, entry) in entries where entry.process == process { remove(token) }
    }

    private mutating func remove(_ token: UInt64) {
        guard let entry = entries.removeValue(forKey: token) else { return }
        if tokens[entry.element] == token { tokens.removeValue(forKey: entry.element) }
    }
}

/// The held items of one provider run, with the secret key and the session of the run. The provider makes one when
/// its run starts. It never serves the key, and it never writes it to disk.
final class ItemRegistry<Element: Hashable & Sendable>: @unchecked Sendable {
    let session: UInt64
    private let key: SymmetricKey
    private let lock = NSLock()
    private var held = HeldItems<Element>()

    /// A new run with a random session and a random key of 32 bytes.
    convenience init() {
        self.init(session: UInt64.random(in: 0...UInt64.max), key: SymmetricKey(size: .bits256))
    }

    init(session: UInt64, key: SymmetricKey) {
        self.session = session
        self.key = key
    }

    func entry(_ token: UInt64) -> HeldItems<Element>.Entry? { lock.withLock { held.entry(token) } }

    var count: Int { lock.withLock { held.count } }

    /// Whether the check digits of `reference` match these values under the key of this run. A press passes the
    /// values of a fresh read: the item, and every item of the menu that lists it, in order. A reference that a client
    /// built or edited, or one whose menu changed since its read, does not match.
    func verifies(_ reference: ItemReference, item: CheckedItem, menu: [CheckedItem]) -> Bool {
        let check = CheckDigits.of(
            key: key, process: reference.process, session: reference.session, token: reference.token, item: item,
            menu: menu
        )
        return check == reference.check
    }

    /// Drops the held elements of each process that `isLive` reports ended.
    func sweep(isLive: (ProcessIncarnation) -> Bool) {
        let processes = lock.withLock { held.processes }
        let ended = processes.filter { !isLive($0) }
        guard !ended.isEmpty else { return }
        lock.withLock { for process in ended { held.drop(process) } }
    }

    /// Holds the items that a completed read listed, and gives the reference of each item in the order of the
    /// snapshot. A separator gets no reference, and the provider holds no separator. A read that lists nothing, such
    /// as one with the status `MISPLACED_APPLE_MENU`, leaves this process and kind of read with no held element.
    func issue(process: ProcessIncarnation, kind: ReadKind, snapshot: Snapshot<Element>) -> [[String?]] {
        let listed = snapshot.menus.flatMap { $0.items.filter { !$0.separator } }
        let tokens = lock.withLock {
            held.replace(process: process, kind: kind, with: listed.map { ($0.element, $0.menu) })
        }
        var next = tokens.makeIterator()
        return snapshot.menus.map { menu in
            menu.items.map { item in
                guard !item.separator, let token = next.next() else { return nil }
                let check = CheckDigits.of(
                    key: key, process: process, session: session, token: token, item: item.checked,
                    menu: snapshot.lists[item.list]
                )
                return ItemReference(process: process, session: session, token: token, check: check).uri
            }
        }
    }
}
