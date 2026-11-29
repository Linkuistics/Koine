/// The steps of `menusAppMenuBar` and `menusAppleMenu` (docs/specs/app-menus.md, "Reading"). The provider passes the
/// consent check, the target lookup and the walk as closures. So `swift test` holds the order of the steps without
/// reading the menus of an app.

/// What a walk of the menu bar of a live app found.
enum WalkResult<Element>: Sendable where Element: Sendable {
    /// The app gives no `AXMenuBar` attribute.
    case noMenuBar
    /// The menu bar items that the read covers, in their order.
    case bar([BarNode<Element>])
}

/// Why a read or a press failed. A failed read read nothing. A failed press pressed nothing, except after an
/// Accessibility error at the press itself, when the app can have acted (`MenuPress`).
enum ReadFailure: Error, Equatable, Sendable {
    /// Koine has no Accessibility consent.
    case permission
    /// The reference names no live app process, or no held item. The value is the message.
    case unavailable(String)
    /// The kernel did not answer for the process. The value is the reason.
    case unreadable(String)
    /// An element did not answer, a call failed, the walk reached its deadline, or the engine cancelled the request.
    /// The value is the message.
    case failed(String)
}

enum MenuRead {
    static let malformed = "The reference does not name a menus target."
    static let gone = "The app is no longer running."
    static let notAnApp = "The process is not an app."

    /// The steps of one read, in the order of the contract:
    ///
    /// 1. Without Accessibility consent, read nothing.
    /// 2. A malformed or wrong-kind reference is `unavailable`.
    /// 3. When the reference names the Koine process, the status is `PROTECTED_TARGET`, before any lookup.
    /// 4. Resolve the target. An ended process, a process with another start instant, or a process that is not an app
    ///    is `unavailable`. An app with the bundle identifier of Koine is `PROTECTED_TARGET`.
    /// 5. Walk the menu bar. An app with no menu bar is `NO_MENU_BAR`. A failed walk fails the read, and no partial
    ///    list is returned.
    /// 6. Split the Apple menu from the menus of the app by its place and its content (`Snapshot.of`).
    static func perform<Element>(
        reference: String,
        kind: ReadKind,
        koine: KoineIdentity,
        consent: () -> Bool,
        lookup: (ProcessIncarnation) -> TargetLookup,
        walk: (ProcessIncarnation) -> Result<WalkResult<Element>, ReadFailure>
    ) -> Result<(process: ProcessIncarnation, snapshot: Snapshot<Element>), ReadFailure> {
        guard consent() else { return .failure(.permission) }
        guard let process = TargetReference.process(reference) else { return .failure(.unavailable(malformed)) }
        if process.pid == koine.pid { return .success((process, .refused(.protectedTarget))) }
        let app: AppFacts
        switch lookup(process) {
        case .gone: return .failure(.unavailable(gone))
        case .unreadable(let reason): return .failure(.unreadable(reason))
        case .live(nil): return .failure(.unavailable(notAnApp))
        case .live(let facts?): app = facts
        }
        if TargetProtection.of(pid: process.pid, bundleIdentifier: app.bundleIdentifier, koine: koine) == .protected {
            return .success((process, .refused(.protectedTarget)))
        }
        switch walk(process) {
        case .failure(let failure): return .failure(failure)
        case .success(.noMenuBar): return .success((process, .refused(.noMenuBar)))
        case .success(.bar(let bar)): return .success((process, Snapshot.of(bar, kind: kind)))
        }
    }
}
