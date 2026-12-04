/// The events of a hold and the order of the steps of its five operations (docs/specs/app-input.md, "Holds"). The
/// provider passes the consent checks, the target lookup, the front app and the event creation as closures, and it
/// passes each time as a plain duration. The logic returns the receipt and the posts, each with its route. So
/// `swift test` holds every operation and every end without a post. A post on a host would hold a key in an app of
/// the developer.

/// The values of `InputHoldRoute`: where the press and the release of each held modifier go.
enum HoldRoute: String, Equatable, Sendable {
    /// Into the event stream of the target, with `CGEventPostToPid`.
    case process = "PROCESS"
    /// At the HID event tap, so the session keyboard state records the held modifiers.
    case session = "SESSION"

    /// The route of a press or a release of a hold on this target.
    func post(_ pid: Int32) -> HoldPostRoute {
        switch self {
        case .process: .process(pid)
        case .session: .session
        }
    }
}

/// Where the provider posts a list of events.
enum HoldPostRoute: Equatable, Sendable {
    /// Into the event stream of this process, with `CGEventPostToPid`.
    case process(Int32)
    /// At the HID event tap.
    case session
}

/// A list of events, in order, and its route.
struct HoldPost<Event> {
    let events: [Event]
    let route: HoldPostRoute
}

extension HoldPost: Equatable where Event: Equatable {}
extension HoldPost: Sendable where Event: Sendable {}

/// An `InputChord`: one key with the modifiers that the chord adds to the held modifiers.
struct HoldChord: Equatable, Sendable {
    let key: InputKey
    let modifiers: [InputModifier]
}

/// The events of a hold, as Modaliser's `KeystrokeEmitter` builds them with `sendKeyDown`, `sendKeystroke` and
/// `sendKeyUp`, in the order of `InputModifier.set`.
enum HoldEvents {
    /// A key-down event for each held modifier. Each event carries the flags of the held modifiers that are down so far.
    static func press(_ held: [InputModifier]) -> [ChordEvent] {
        var down: UInt64 = 0
        return InputModifier.set(held).map { modifier in
            down |= modifier.flag
            return ChordEvent(keyCode: modifier.keyCode, keyDown: true, flags: down)
        }
    }

    /// A key-down event for each modifier that the chord adds and the hold does not hold. Then a key-down and a key-up
    /// event for the key, with the flags of the held and the added modifiers. Then a key-up event for each added
    /// modifier, in the reverse order. Each modifier event carries the flags of the modifiers that are down after it.
    /// The held modifiers stay down.
    static func chord(_ chord: HoldChord, held list: [InputModifier]) -> [ChordEvent] {
        let held = InputModifier.set(list)
        let added = InputModifier.set(chord.modifiers).filter { !held.contains($0) }
        var down = held.reduce(UInt64(0)) { $0 | $1.flag }
        var events: [ChordEvent] = []
        for modifier in added {
            down |= modifier.flag
            events.append(ChordEvent(keyCode: modifier.keyCode, keyDown: true, flags: down))
        }
        events.append(ChordEvent(keyCode: chord.key.keyCode, keyDown: true, flags: down))
        events.append(ChordEvent(keyCode: chord.key.keyCode, keyDown: false, flags: down))
        for modifier in added.reversed() {
            down &= ~modifier.flag
            events.append(ChordEvent(keyCode: modifier.keyCode, keyDown: false, flags: down))
        }
        return events
    }

    /// A key-up event for each held modifier, in the reverse order. Each event carries the flags of the held modifiers
    /// that are still down.
    static func release(_ held: [InputModifier]) -> [ChordEvent] {
        let modifiers = InputModifier.set(held)
        var down = modifiers.reduce(UInt64(0)) { $0 | $1.flag }
        return modifiers.reversed().map { modifier in
            down &= ~modifier.flag
            return ChordEvent(keyCode: modifier.keyCode, keyDown: false, flags: down)
        }
    }
}

/// The values of `InputHoldOutcome`.
enum HoldOutcome: String, Equatable, Sendable {
    case started = "STARTED"
    case stepped = "STEPPED"
    case renewed = "RENEWED"
    case confirmed = "CONFIRMED"
    case cancelled = "CANCELLED"
    case ended = "ENDED"
    case protectedTarget = "PROTECTED_TARGET"
    case holdOpen = "HOLD_OPEN"
    case targetNotFront = "TARGET_NOT_FRONT"
}

/// An `InputHoldReceipt`. The hold is nil exactly after `PROTECTED_TARGET`, `HOLD_OPEN` and `TARGET_NOT_FRONT`. The
/// end is nil while the hold is open.
struct HoldReceipt: Equatable, Sendable {
    let outcome: HoldOutcome
    let hold: String?
    let end: InteractionEnd?
}

/// Why an operation failed. In each case, Koine sent nothing and left the hold as it was.
enum HoldFailure: Error, Equatable, Sendable {
    /// Start named no held modifier. Koine attempted nothing.
    case invalidModifiers
    /// A consent check failed. The value is the message of `PostingConsent.refusal`.
    case permission(String)
    /// The reference names no live app process, or no hold that Koine keeps. The value is the message.
    case unavailable(String)
    /// The kernel did not answer for the process. The value is the reason.
    case unreadable(String)
    /// macOS did not create every event of the operation.
    case eventNotCreated
}

/// A call on a hold after Start.
enum HoldCall: Equatable, Sendable {
    case step(HoldChord)
    case renew
    case confirm
    case cancel
}

/// What the cleanup of a hold needs: its target, its held modifiers, its cancel chord and its route.
struct HeldInteraction: Equatable, Sendable {
    let target: ProcessIncarnation
    let modifiers: [InputModifier]
    let cancel: HoldChord
    let route: HoldRoute
}

/// The reads and the event creation of the native part. The logic calls each one only at its step.
struct HoldEnvironment<Event> {
    let consent: () -> PostingConsent
    let lookup: (ProcessIncarnation) -> TargetLookup
    /// The process identifier of the front app, or nil when macOS reports none.
    let front: () -> Int32?
    /// The events, in order, or nil when macOS does not create one.
    let create: ([ChordEvent]) -> [Event]?
}

/// What an operation returns: its result and the posts that the provider makes, in order, in the same turn.
struct HoldAction<Event> {
    let result: Result<HoldReceipt, HoldFailure>
    let posts: [HoldPost<Event>]

    static func failure(_ failure: HoldFailure) -> HoldAction { HoldAction(result: .failure(failure), posts: []) }

    static func receipt(_ outcome: HoldOutcome, hold: String? = nil, end: InteractionEnd? = nil, posts: [HoldPost<Event>] = [])
        -> HoldAction
    {
        HoldAction(result: .success(HoldReceipt(outcome: outcome, hold: hold, end: end)), posts: posts)
    }
}

/// The holds of one run of Koine: at most one open hold, and the ends of the latest 256.
struct Holds: Sendable {
    static let prefix = "koine://input/hold/"
    static let malformed = "The reference does not name a hold."
    static let unknown = "Koine keeps no hold with this reference."

    private(set) var ledger: InteractionLedger<HeldInteraction>

    init(run: String) { ledger = InteractionLedger(prefix: Self.prefix, run: run) }

    /// The deadline of the open hold, for the timer of the provider.
    var deadline: Duration? { ledger.current?.deadline }

    // MARK: Starting a hold

    /// The steps of Start, in the order of the contract:
    ///
    /// 1. An empty list of held modifiers is an invalid argument.
    /// 2. When a consent check fails, send nothing.
    /// 3. Resolve the target as a chord does. A malformed or wrong-kind reference, an ended process or a process with
    ///    another start instant is `unavailable`.
    /// 4. When the target is Koine, the outcome is `PROTECTED_TARGET`.
    /// 5. When macOS does not report the process as an app, it is `unavailable`.
    /// 6. When a hold is open, the outcome is `HOLD_OPEN`.
    /// 7. When the host reported the grant of the request as ended, record the new hold as ended with
    ///    `GRANT_REVOKED`. The outcome is `ENDED`, and the hold sends nothing.
    /// 8. On the session route, when the target is not the front app, the outcome is `TARGET_NOT_FRONT`.
    /// 9. Create every event of the press and the opening chord. When macOS does not create one, send nothing.
    /// 10. Open the hold with the grant scope, start the bound and record whether the target is the front app. The
    ///     posts are the press by the route and the opening chord to the target. The outcome is `STARTED`.
    ///
    /// Every refusal comes before the first event.
    mutating func start<Event>(
        target reference: String, modifiers list: [InputModifier], opening: HoldChord, cancel: HoldChord,
        route: HoldRoute, scope: String, koine: KoineIdentity, now: Duration, environment: HoldEnvironment<Event>
    ) -> HoldAction<Event> {
        let held = InputModifier.set(list)
        guard !held.isEmpty else { return .failure(.invalidModifiers) }
        if let refusal = environment.consent().refusal { return .failure(.permission(refusal)) }
        guard let process = InputReference.process(reference) else { return .failure(.unavailable(Keystroke.malformed)) }
        let app: AppFacts?
        switch environment.lookup(process) {
        case .gone: return .failure(.unavailable(Keystroke.gone))
        case .unreadable(let reason): return .failure(.unreadable(reason))
        case .live(let facts): app = facts
        }
        if TargetProtection.of(pid: process.pid, bundleIdentifier: app?.bundleIdentifier, koine: koine) == .protected {
            return .receipt(.protectedTarget)
        }
        guard app != nil else { return .failure(.unavailable(Keystroke.notAnApp)) }
        guard ledger.current == nil else { return .receipt(.holdOpen) }
        if ledger.hasEnded(scope: scope) {
            // Nothing was sent, so nothing needs cleanup: every event of the end, which is none, was posted.
            let end = InteractionEnd(reason: .grantRevoked, cleanup: .sent)
            return .receipt(.ended, hold: ledger.record(end), end: end)
        }
        if route == .session, environment.front() != process.pid { return .receipt(.targetNotFront) }
        let press = HoldEvents.press(held)
        let opened = HoldEvents.chord(opening, held: held)
        guard let events = environment.create(press + opened), events.count == press.count + opened.count else {
            return .failure(.eventNotCreated)
        }
        // A session hold read the front app at its check, in this turn, so its target is in front.
        let front = route == .session ? process.pid : environment.front()
        let hold = ledger.open(
            HeldInteraction(target: process, modifiers: held, cancel: cancel, route: route), targetPid: process.pid,
            frontPid: front, scope: scope, now: now
        )
        return .receipt(
            .started, hold: hold,
            posts: [
                HoldPost(events: Array(events[..<press.count]), route: route.post(process.pid)),
                HoldPost(events: Array(events[press.count...]), route: .process(process.pid)),
            ]
        )
    }

    // MARK: A call on an open hold

    /// The steps of Step, Renew, Confirm and Cancel, in the order of the contract:
    ///
    /// 1. Resolve the hold reference. An ended hold gives `ENDED` with its end, and a reference of another run gives
    ///    `KOINE_STOPPED` with `UNCONFIRMED`. This step needs no consent.
    /// 2. When a consent check fails, send nothing and leave the hold as it was.
    /// 3. Resolve the target again. When the process has ended, end the hold with `TARGET_ENDED`.
    /// 4. At or after the deadline, end the hold with `INACTIVE`.
    /// 5. Read the front app. When another app is in front after the target has been in front, end the hold with
    ///    `FRONT_APP_CHANGED`.
    /// 6. Create every event of the call. When macOS does not create one, send nothing and keep the hold open.
    /// 7. Post the events. A step and a renewal renew the bound. Confirm and Cancel end the hold.
    ///
    /// An end at step 3, 4 or 5 posts the cleanup of that end and no event of the call, and the outcome is `ENDED`.
    mutating func call<Event>(
        _ call: HoldCall, hold reference: String, now: Duration, environment: HoldEnvironment<Event>
    ) -> HoldAction<Event> {
        let open: OpenInteraction<HeldInteraction>
        switch ledger.lookup(reference) {
        case .malformed: return .failure(.unavailable(Self.malformed))
        case .unknown: return .failure(.unavailable(Self.unknown))
        case .earlierRun:
            return .receipt(.ended, hold: reference, end: InteractionEnd(reason: .koineStopped, cleanup: .unconfirmed))
        case .ended(let end): return .receipt(.ended, hold: reference, end: end)
        case .open(let interaction): open = interaction
        }
        if let refusal = environment.consent().refusal { return .failure(.permission(refusal)) }
        let held = open.interaction
        switch environment.lookup(held.target) {
        case .gone: return found(.targetEnded, hold: reference, environment: environment)
        case .unreadable(let reason): return .failure(.unreadable(reason))
        case .live: break
        }
        if ledger.expired(at: now) { return found(.inactive, hold: reference, environment: environment) }
        if ledger.frontApp(environment.front()) {
            return found(.frontAppChanged, hold: reference, environment: environment)
        }
        let pid = held.target.pid
        let plan: [(events: [ChordEvent], route: HoldPostRoute)] =
            switch call {
            case .step(let chord): [(HoldEvents.chord(chord, held: held.modifiers), .process(pid))]
            case .renew: []
            case .confirm: [(HoldEvents.release(held.modifiers), held.route.post(pid))]
            case .cancel:
                [
                    (HoldEvents.chord(held.cancel, held: held.modifiers), .process(pid)),
                    (HoldEvents.release(held.modifiers), held.route.post(pid)),
                ]
            }
        let all = plan.flatMap(\.events)
        var posts: [HoldPost<Event>] = []
        if !all.isEmpty {
            guard let created = environment.create(all), created.count == all.count else {
                return .failure(.eventNotCreated)
            }
            var rest = created[...]
            for part in plan {
                posts.append(HoldPost(events: Array(rest.prefix(part.events.count)), route: part.route))
                rest = rest.dropFirst(part.events.count)
            }
        }
        switch call {
        case .step, .renew:
            ledger.renew(now: now)
            return .receipt(call == .renew ? .renewed : .stepped, hold: reference, posts: posts)
        case .confirm, .cancel:
            let end = InteractionEnd(reason: call == .confirm ? .confirmed : .cancelled, cleanup: .sent)
            ledger.end(end)
            return .receipt(call == .confirm ? .confirmed : .cancelled, hold: reference, end: end, posts: posts)
        }
    }

    /// A call that found an end: Koine ends the hold with the cleanup of that end, and it sends no event of the call.
    private mutating func found<Event>(
        _ reason: InteractionEndReason, hold reference: String, environment: HoldEnvironment<Event>
    ) -> HoldAction<Event> {
        let (posts, end) = finish(reason, environment: environment)
        return .receipt(.ended, hold: reference, end: end, posts: posts)
    }

    // MARK: How Koine ends a hold

    /// `NSWorkspace.didActivateApplicationNotification` named this app. After the target has been in front, another
    /// app ends the hold as a cancel.
    mutating func frontChanged<Event>(to pid: Int32?, environment: HoldEnvironment<Event>) -> [HoldPost<Event>] {
        guard ledger.frontApp(pid) else { return [] }
        return finish(.frontAppChanged, environment: environment).posts
    }

    /// The timer fired at this time. At or after the deadline, it ends the hold as a cancel.
    mutating func time<Event>(_ now: Duration, environment: HoldEnvironment<Event>) -> [HoldPost<Event>] {
        guard ledger.expired(at: now) else { return [] }
        return finish(.inactive, environment: environment).posts
    }

    /// `NSWorkspace.didTerminateApplicationNotification` named this process.
    mutating func targetEnded<Event>(pid: Int32, environment: HoldEnvironment<Event>) -> [HoldPost<Event>] {
        guard ledger.current?.targetPid == pid else { return [] }
        return finish(.targetEnded, environment: environment).posts
    }

    /// The host calls `Provider.grantEnded(_:)` after it commits a revocation. The logic keeps the scope for the run,
    /// and it ends the open hold of that scope as a cancel.
    mutating func grantEnded<Event>(_ scope: String, environment: HoldEnvironment<Event>) -> [HoldPost<Event>] {
        guard ledger.grantEnded(scope) else { return [] }
        return finish(.grantRevoked, environment: environment).posts
    }

    /// The host calls `Provider.stop()` when Koine quits in order. It ends the open hold as a cancel.
    mutating func stop<Event>(environment: HoldEnvironment<Event>) -> [HoldPost<Event>] {
        guard ledger.current != nil else { return [] }
        return finish(.koineStopped, environment: environment).posts
    }

    /// Ends the open hold and returns its cleanup. Every end except `TARGET_ENDED` is a cancel: the cancel chord to the
    /// target, then the release by the route. After `TARGET_ENDED`, only a session hold has a release, at the HID
    /// event tap, because the session keyboard state outlives the target.
    ///
    /// The cancel chord posts whole or not at all, so it cannot leave a key down. The release posts each event that
    /// macOS creates. Without consent, or with an event that macOS does not create, the cleanup is `UNCONFIRMED`.
    private mutating func finish<Event>(_ reason: InteractionEndReason, environment: HoldEnvironment<Event>)
        -> (posts: [HoldPost<Event>], end: InteractionEnd)
    {
        guard let held = ledger.current?.interaction else {
            return ([], InteractionEnd(reason: reason, cleanup: .sent))
        }
        let pid = held.target.pid
        let chord = reason == .targetEnded ? [] : HoldEvents.chord(held.cancel, held: held.modifiers)
        let release = reason == .targetEnded && held.route == .process ? [] : HoldEvents.release(held.modifiers)
        var complete = true
        var posts: [HoldPost<Event>] = []
        if !(chord.isEmpty && release.isEmpty), environment.consent().refusal != nil { complete = false }
        if !chord.isEmpty {
            if let created = environment.create(chord), created.count == chord.count {
                posts.append(HoldPost(events: created, route: .process(pid)))
            } else {
                complete = false
            }
        }
        var released: [Event] = []
        for event in release {
            if let created = environment.create([event]), created.count == 1 {
                released.append(created[0])
            } else {
                complete = false
            }
        }
        if !released.isEmpty { posts.append(HoldPost(events: released, route: held.route.post(pid))) }
        let end = InteractionEnd(reason: reason, cleanup: complete ? .sent : .unconfirmed)
        ledger.end(end)
        return (posts, end)
    }
}
