/// The steps of `menusPressItem` and `menusPressAppleMenuItem` (docs/specs/app-menus.md, "The check before a press",
/// "Pressing an item of the app" and "Pressing an item of the Apple menu"). The provider passes the consent check, the
/// process check and the Accessibility calls in. So `swift test` holds the order of the steps and the decision to press
/// or refuse, from plain values, without a press on any app.

/// The outcomes of `MenusItemPressOutcome` and `MenusAppleMenuPressOutcome`, together. Every outcome except `pressed`
/// pressed nothing.
enum PressOutcome: Equatable, Sendable {
    case pressed
    /// A title or a shortcut of the item or of its menu differs from the read, or no read of this run issued the check
    /// digits.
    case changed
    case hasSubmenu
    case disabled
    /// The item belongs to the other press operation, by the read that listed it or by its live place.
    case otherOperation
    case protectedTarget

    /// The served enum value. A press of app items calls the other operation `APPLE_MENU_ITEM`, and a press of the
    /// Apple menu calls it `APP_MENU_ITEM`.
    func value(pressing kind: ReadKind) -> String {
        switch self {
        case .pressed: "PRESSED"
        case .changed: "CHANGED"
        case .hasSubmenu: "HAS_SUBMENU"
        case .disabled: "DISABLED"
        case .protectedTarget: "PROTECTED_TARGET"
        case .otherOperation: kind == .appMenuBar ? "APPLE_MENU_ITEM" : "APP_MENU_ITEM"
        }
    }
}

/// Where the held element is now, from its menu up to the live menu bar (step 8).
struct LivePlace: Equatable, Sendable {
    /// The place of its menu bar item among the children of the live `AXMenuBar`. Place 0 is the Apple menu.
    let barPlace: Int
    /// Whether a menu on the way, from the menu that lists the element up to the menu under the menu bar item, has an
    /// item with the identifier of About This Mac.
    let aboutThisMacOnTheWay: Bool
    /// Whether the menu under the menu bar item has an item with the identifier of About This Mac.
    let aboutThisMacInTopMenu: Bool

    /// Whether this place lets the press of `kind` act. An app item is under a later menu bar item, and no menu above
    /// it is the Apple menu by its content. An Apple menu item is under the first menu bar item, and that menu is the
    /// Apple menu by its content.
    func admits(_ kind: ReadKind) -> Bool {
        switch kind {
        case .appMenuBar: barPlace > 0 && !aboutThisMacOnTheWay
        case .appleMenu: barPlace == 0 && aboutThisMacInTopMenu
        }
    }
}

/// The values that a press reads from the held element in one call (step 9).
struct PressFacts: Equatable, Sendable {
    let item: ItemFacts
    /// Whether the element has an `AXMenu` child, listed or not.
    let hasSubmenu: Bool
}

/// The Accessibility calls of a press, on the held elements. Each call throws `ReadFailure` when it fails, when the
/// deadline passed, or when the engine cancelled the request. The provider implements it on `AXUIElement`, and a test
/// on plain values.
protocol PressSystem {
    associatedtype Element: Hashable & Sendable

    /// The items of the menu, in order (step 7).
    func items(of menu: Element) throws -> [Element]
    /// The place of the menu among the live menu bar items, with the content of each menu on the way (step 8). Nil when
    /// the way up from the menu does not reach a menu bar item of the live menu bar.
    func place(of menu: Element) throws -> LivePlace?
    /// The title, the shortcut, the enabled state and the submenu of the item, in one call (step 9).
    func facts(of item: Element) throws -> PressFacts
    /// The title and the shortcut of another item of the menu, in one call (step 9).
    func checked(_ item: Element) throws -> CheckedItem
    /// The Accessibility press action on the item (step 10). It starts only before the deadline and without
    /// cancellation.
    func press(_ item: Element) throws
}

enum MenuPress {
    static let malformed = "The reference does not name a menus item."
    static let notHeld = "Koine holds no item for this reference. Read the menu again."
    static let gone = "The app is no longer running."
    static let notListed = "The menu no longer lists this item. Read the menu again."
    static let lost = "Koine cannot follow this item to the menu bar of the app. Read the menu again."

    /// The steps of one press, in the order of the contract. `kind` is the read whose items this operation presses:
    /// `.appMenuBar` for `menusPressItem`, and `.appleMenu` for `menusPressAppleMenuItem`.
    ///
    /// 1. Without Accessibility consent, press nothing.
    /// 2. A malformed or wrong-kind reference is `unavailable`.
    /// 3. A reference that names the Koine process is `PROTECTED_TARGET`, before the search for a held element. So the
    ///    refusal holds for any reference that a client builds.
    /// 4. A reference that names no held element of this run, for this process, is `unavailable`.
    /// 5. An item from the read of the other operation is the other operation.
    /// 6. An ended process incarnation is `unavailable`.
    /// 7. When the menu that listed the element no longer lists it, the press is `unavailable`.
    /// 8. When the live place of the element does not admit this press, it is the other operation. When the way up
    ///    cannot be followed, it is `unavailable`.
    /// 9. Fresh values that do not match the check digits are `CHANGED`. Otherwise, a submenu is `HAS_SUBMENU`, and a
    ///    disabled item is `DISABLED`.
    /// 10. Press, and the outcome is `PRESSED`. A failure here is `failed`, because the app can have acted.
    ///
    /// Steps 1 to 9 press nothing. Koine never chooses another item by title, position or path.
    static func perform<System: PressSystem>(
        reference uri: String,
        kind: ReadKind,
        koine: KoineIdentity,
        consent: () -> Bool,
        registry: ItemRegistry<System.Element>,
        isLive: (ProcessIncarnation) -> Bool,
        system: System
    ) -> Result<PressOutcome, ReadFailure> {
        guard consent() else { return .failure(.permission) }
        guard let reference = ItemReference(uri) else { return .failure(.unavailable(malformed)) }
        if reference.process.pid == koine.pid { return .success(.protectedTarget) }
        guard reference.session == registry.session, let entry = registry.entry(reference.token),
            entry.process == reference.process
        else { return .failure(.unavailable(notHeld)) }
        if entry.kind != kind { return .success(.otherOperation) }
        guard isLive(reference.process) else { return .failure(.unavailable(gone)) }
        do {
            let items = try system.items(of: entry.menu)
            guard let index = items.firstIndex(of: entry.element) else { return .failure(.unavailable(notListed)) }
            guard let place = try system.place(of: entry.menu) else { return .failure(.unavailable(lost)) }
            guard place.admits(kind) else { return .success(.otherOperation) }
            let facts = try system.facts(of: entry.element)
            let item = CheckedItem(facts.item)
            var menu: [CheckedItem] = []
            for (place, other) in items.enumerated() { menu.append(place == index ? item : try system.checked(other)) }
            guard registry.verifies(reference, item: item, menu: menu) else { return .success(.changed) }
            if facts.hasSubmenu { return .success(.hasSubmenu) }
            guard facts.item.enabled == true else { return .success(.disabled) }
            try system.press(entry.element)
            return .success(.pressed)
        } catch let failure as ReadFailure {
            return .failure(failure)
        } catch {
            return .failure(.failed("An Accessibility call failed."))
        }
    }
}
