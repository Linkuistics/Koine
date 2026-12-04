import Testing

@testable import InputProviderLogic

/// The events of a hold, the order of the steps of its five operations, and the ends that Koine chooses. The contract
/// is "Holds" in docs/specs/app-input.md. The closures record what the provider would do, the test clock is a plain
/// duration, and nothing posts an event.
struct HoldTests {
    static let koine = KoineIdentity(pid: 400, bundleIdentifier: "dev.antony.Koine")
    static let dia = AppFacts(localizedName: "Dia", executableName: "Dia", bundleIdentifier: "company.thebrowser.dia")
    static let target = "koine://input/target/900/1764300000000001"
    static let run = "0123456789abcdef0123456789abcdef"
    /// The grant scope of the requests in these tests, and the scope of another grant.
    static let scope = "00112233445566778899aabbccddeeff"
    static let otherScope = "ffeeddccbbaa99887766554433221100"
    static let granted = PostingConsent(accessibility: true, posting: true)
    static let withheld = PostingConsent(accessibility: true, posting: false)

    static let control: UInt64 = 0x0004_0000
    static let shift: UInt64 = 0x0002_0000
    static let tab = HoldChord(key: .tab, modifiers: [])
    static let shiftTab = HoldChord(key: .tab, modifiers: [.shift])
    static let escape = HoldChord(key: .escape, modifiers: [])

    static func down(_ code: UInt16, _ flags: UInt64) -> ChordEvent { ChordEvent(keyCode: code, keyDown: true, flags: flags) }
    static func up(_ code: UInt16, _ flags: UInt64) -> ChordEvent { ChordEvent(keyCode: code, keyDown: false, flags: flags) }

    /// Control down, and the events of Tab and Escape with Control held.
    static let pressControl = [down(59, control)]
    static let tabHeld = [down(48, control), up(48, control)]
    static let escapeHeld = [down(53, control), up(53, control)]
    static let releaseControl = [up(59, 0)]

    /// What the native part would find, and a record of what the logic asked for, in order.
    final class World {
        var consent = HoldTests.granted
        var lookup = TargetLookup.live(app: HoldTests.dia)
        var front: Int32? = 900
        var fails: ([ChordEvent]) -> Bool = { _ in false }
        var log: [String] = []

        var environment: HoldEnvironment<ChordEvent> {
            HoldEnvironment(
                consent: {
                    self.log.append("consent")
                    return self.consent
                },
                lookup: { _ in
                    self.log.append("lookup")
                    return self.lookup
                },
                front: {
                    self.log.append("front")
                    return self.front
                },
                create: { events in
                    self.log.append("create")
                    return self.fails(events) ? nil : events
                }
            )
        }
    }

    func start(
        _ holds: inout Holds, _ world: World, route: HoldRoute = .process, modifiers: [InputModifier] = [.control],
        reference: String = Self.target, scope: String = Self.scope, now: Duration = .zero
    ) -> HoldAction<ChordEvent> {
        holds.start(
            target: reference, modifiers: modifiers, opening: Self.tab, cancel: Self.escape, route: route,
            scope: scope, koine: Self.koine, now: now, environment: world.environment
        )
    }

    /// A ledger with one open hold, started at time zero with Dia in front, and a fresh log.
    func opened(route: HoldRoute = .process, front: Int32? = 900) -> (Holds, World, String) {
        var holds = Holds(run: Self.run)
        let world = World()
        world.front = front
        let action = start(&holds, world, route: route)
        world.log = []
        return (holds, world, (try? action.result.get().hold ?? nil) ?? "")
    }

    // MARK: The events of a hold

    /// The press carries the flags of the held modifiers that are down so far, in the order Control, Shift, Option
    /// and Command, whatever the order of the list.
    @Test func thePressFollowsTheOrderOfTheModifiers() {
        #expect(HoldEvents.press([.control]) == Self.pressControl)
        #expect(
            HoldEvents.press([.shift, .control, .shift])
                == [Self.down(59, Self.control), Self.down(56, Self.control | Self.shift)])
    }

    /// A chord presses only the modifiers that it adds, and it leaves the held modifiers down.
    @Test func aChordAddsOnlyTheModifiersThatTheHoldDoesNotHold() {
        #expect(HoldEvents.chord(Self.tab, held: [.control]) == Self.tabHeld)
        let both = Self.control | Self.shift
        #expect(
            HoldEvents.chord(Self.shiftTab, held: [.control])
                == [Self.down(56, both), Self.down(48, both), Self.up(48, both), Self.up(56, Self.control)])
        #expect(HoldEvents.chord(HoldChord(key: .tab, modifiers: [.control]), held: [.control]) == Self.tabHeld)
    }

    /// The release goes in the reverse order, and each event carries the flags of the modifiers still down.
    @Test func theReleaseGoesInTheReverseOrder() {
        #expect(HoldEvents.release([.control]) == Self.releaseControl)
        #expect(HoldEvents.release([.shift, .control]) == [Self.up(56, Self.control), Self.up(59, 0)])
    }

    // MARK: Starting a hold

    /// On the process route, the press and the opening chord go into the event stream of the target.
    @Test func aProcessStartPostsEverythingToTheTarget() throws {
        var holds = Holds(run: Self.run)
        let world = World()
        world.front = 500
        let action = start(&holds, world)
        #expect(
            try action.result.get()
                == HoldReceipt(outcome: .started, hold: "koine://input/hold/\(Self.run)/1", end: nil))
        #expect(
            action.posts == [
                HoldPost(events: Self.pressControl, route: .process(900)),
                HoldPost(events: Self.tabHeld, route: .process(900)),
            ])
        #expect(world.log == ["consent", "lookup", "create", "front"])
        #expect(holds.deadline == .seconds(10))
        #expect(holds.ledger.current?.targetHasBeenFront == false)
    }

    /// On the session route, the press goes to the HID event tap, and the opening chord to the target alone.
    @Test func aSessionStartPostsThePressAtTheEventTap() throws {
        var holds = Holds(run: Self.run)
        let world = World()
        let action = start(&holds, world, route: .session)
        #expect(try action.result.get().outcome == .started)
        #expect(
            action.posts == [
                HoldPost(events: Self.pressControl, route: .session),
                HoldPost(events: Self.tabHeld, route: .process(900)),
            ])
        #expect(world.log == ["consent", "lookup", "front", "create"])
        #expect(holds.ledger.current?.targetHasBeenFront == true)
    }

    /// Each refusal comes before the first event, in the order of the contract, and creates no event.
    @Test func aStartRefusesInTheOrderOfTheContract() {
        func refused(
            _ subject: String, _ expected: Result<HoldReceipt, HoldFailure>, log: [String],
            modifiers: [InputModifier] = [.control], reference: String = Self.target, route: HoldRoute = .process,
            open: Bool = false, revoked: Bool = false, configure: (World) -> Void = { _ in }
        ) {
            var holds = Holds(run: Self.run)
            if open { _ = start(&holds, World(), scope: Self.otherScope) }
            if revoked { _ = holds.grantEnded(Self.scope, environment: World().environment) }
            let world = World()
            configure(world)
            let action = start(&holds, world, route: route, modifiers: modifiers, reference: reference)
            #expect(action.result == expected, "\(subject)")
            #expect(action.posts.isEmpty, "\(subject)")
            #expect(world.log == log, "\(subject)")
            #expect(holds.ledger.current == nil || open, "\(subject)")
        }
        refused("an empty list", .failure(.invalidModifiers), log: [], modifiers: [])
        refused(
            "no consent", .failure(.permission(Self.withheld.refusal ?? "")), log: ["consent"],
            configure: { $0.consent = Self.withheld })
        refused(
            "a malformed reference", .failure(.unavailable(Keystroke.malformed)), log: ["consent"],
            reference: "koine://input/hold/\(Self.run)/1")
        refused(
            "an ended process", .failure(.unavailable(Keystroke.gone)), log: ["consent", "lookup"],
            configure: { $0.lookup = .gone })
        refused(
            "an unreadable process", .failure(.unreadable("EPERM")), log: ["consent", "lookup"],
            configure: { $0.lookup = .unreadable("EPERM") })
        refused(
            "Koine itself", .success(HoldReceipt(outcome: .protectedTarget, hold: nil, end: nil)),
            log: ["consent", "lookup"], reference: "koine://input/target/400/1764300000000001")
        refused(
            "Koine itself while a hold is open", .success(HoldReceipt(outcome: .protectedTarget, hold: nil, end: nil)),
            log: ["consent", "lookup"], reference: "koine://input/target/400/1764300000000001", open: true)
        refused(
            "not an app", .failure(.unavailable(Keystroke.notAnApp)), log: ["consent", "lookup"],
            configure: { $0.lookup = .live(app: nil) })
        refused(
            "a hold is open", .success(HoldReceipt(outcome: .holdOpen, hold: nil, end: nil)),
            log: ["consent", "lookup"], open: true)
        refused(
            "a hold is open and the grant was revoked", .success(HoldReceipt(outcome: .holdOpen, hold: nil, end: nil)),
            log: ["consent", "lookup"], open: true, revoked: true)
        let revokedEnd = InteractionEnd(reason: .grantRevoked, cleanup: .sent)
        refused(
            "a revoked grant",
            .success(HoldReceipt(outcome: .ended, hold: "koine://input/hold/\(Self.run)/1", end: revokedEnd)),
            log: ["consent", "lookup"], revoked: true)
        refused(
            "a revoked grant on the session route with the target not in front",
            .success(HoldReceipt(outcome: .ended, hold: "koine://input/hold/\(Self.run)/1", end: revokedEnd)),
            log: ["consent", "lookup"], route: .session, revoked: true, configure: { $0.front = 500 })
        refused(
            "a session hold on a target that is not in front",
            .success(HoldReceipt(outcome: .targetNotFront, hold: nil, end: nil)), log: ["consent", "lookup", "front"],
            route: .session, configure: { $0.front = 500 })
        refused(
            "an event that macOS does not create", .failure(.eventNotCreated), log: ["consent", "lookup", "create"],
            configure: { world in world.fails = { _ in true } })
    }

    /// A Start that created no event opened no hold, so the next Start takes the first serial.
    @Test func aFailedStartOpensNoHold() throws {
        var holds = Holds(run: Self.run)
        let world = World()
        world.fails = { _ in true }
        _ = start(&holds, world)
        world.fails = { _ in false }
        #expect(try start(&holds, world).result.get().hold == "koine://input/hold/\(Self.run)/1")
    }

    // MARK: A call on an open hold

    /// A step sends one chord with the held modifiers down, into the event stream of the target, on either route. It
    /// renews the bound.
    @Test(arguments: [HoldRoute.process, .session])
    func aStepSendsOneChordToTheTarget(route: HoldRoute) throws {
        var (holds, world, hold) = opened(route: route)
        let action = holds.call(.step(Self.tab), hold: hold, now: .seconds(4), environment: world.environment)
        #expect(try action.result.get() == HoldReceipt(outcome: .stepped, hold: hold, end: nil))
        #expect(action.posts == [HoldPost(events: Self.tabHeld, route: .process(900))])
        #expect(world.log == ["consent", "lookup", "front", "create"])
        #expect(holds.deadline == .seconds(14))
    }

    @Test func aRenewalSendsNothingAndRenewsTheBound() throws {
        var (holds, world, hold) = opened()
        let action = holds.call(.renew, hold: hold, now: .seconds(9), environment: world.environment)
        #expect(try action.result.get() == HoldReceipt(outcome: .renewed, hold: hold, end: nil))
        #expect(action.posts.isEmpty)
        #expect(holds.deadline == .seconds(19))
    }

    /// Confirm releases the held modifiers by the route of the hold, and the receipt holds the end.
    @Test(arguments: [(HoldRoute.process, HoldPostRoute.process(900)), (.session, .session)])
    func confirmReleasesByTheRouteOfTheHold(route: HoldRoute, release: HoldPostRoute) throws {
        var (holds, world, hold) = opened(route: route)
        let action = holds.call(.confirm, hold: hold, now: .seconds(3), environment: world.environment)
        let end = InteractionEnd(reason: .confirmed, cleanup: .sent)
        #expect(try action.result.get() == HoldReceipt(outcome: .confirmed, hold: hold, end: end))
        #expect(action.posts == [HoldPost(events: Self.releaseControl, route: release)])
        #expect(holds.ledger.current == nil)
    }

    /// Cancel sends the cancel chord to the target, and then it releases the held modifiers by the route.
    @Test(arguments: [(HoldRoute.process, HoldPostRoute.process(900)), (.session, .session)])
    func cancelSendsTheCancelChordThenTheRelease(route: HoldRoute, release: HoldPostRoute) throws {
        var (holds, world, hold) = opened(route: route)
        let action = holds.call(.cancel, hold: hold, now: .seconds(3), environment: world.environment)
        let end = InteractionEnd(reason: .cancelled, cleanup: .sent)
        #expect(try action.result.get() == HoldReceipt(outcome: .cancelled, hold: hold, end: end))
        #expect(
            action.posts == [
                HoldPost(events: Self.escapeHeld, route: .process(900)),
                HoldPost(events: Self.releaseControl, route: release),
            ])
    }

    // MARK: The order of the steps

    /// A stored end needs no consent: the call resolves the hold reference first, and it sends nothing.
    @Test func aStoredEndIsReportedWithoutConsent() throws {
        var (holds, world, hold) = opened()
        _ = holds.call(.confirm, hold: hold, now: .seconds(1), environment: world.environment)
        world.consent = PostingConsent(accessibility: false, posting: false)
        world.log = []
        for call in [HoldCall.step(Self.tab), .renew, .confirm, .cancel] {
            let action = holds.call(call, hold: hold, now: .seconds(2), environment: world.environment)
            let end = InteractionEnd(reason: .confirmed, cleanup: .sent)
            #expect(try action.result.get() == HoldReceipt(outcome: .ended, hold: hold, end: end))
            #expect(action.posts.isEmpty)
        }
        #expect(world.log.isEmpty)
    }

    /// A reference of an earlier run is a hold that ended when Koine stopped. Koine cannot know its cleanup.
    @Test func aReferenceOfAnEarlierRunReportsKoineStoppedWithoutConsent() throws {
        var holds = Holds(run: Self.run)
        let world = World()
        world.consent = PostingConsent(accessibility: false, posting: false)
        let earlier = "koine://input/hold/fedcba9876543210fedcba9876543210/3"
        let action = holds.call(.cancel, hold: earlier, now: .zero, environment: world.environment)
        let end = InteractionEnd(reason: .koineStopped, cleanup: .unconfirmed)
        #expect(try action.result.get() == HoldReceipt(outcome: .ended, hold: earlier, end: end))
        #expect(action.posts.isEmpty)
        #expect(world.log.isEmpty)
    }

    @Test(arguments: [
        "koine://input/hold/\(HoldTests.run)/2", "koine://input/hold/\(HoldTests.run)/01",
        "koine://input/target/900/1764300000000001", "koine://input/hold/nope/1",
    ])
    func aReferenceThatNamesNoKeptHoldIsUnavailable(reference: String) {
        var (holds, world, _) = opened()
        let action = holds.call(.step(Self.tab), hold: reference, now: .seconds(1), environment: world.environment)
        guard case .failure(.unavailable) = action.result else {
            Issue.record("expected unavailable, got \(action.result)")
            return
        }
        #expect(action.posts.isEmpty)
        #expect(world.log.isEmpty)
        #expect(holds.ledger.current != nil)
    }

    /// Without consent, a call on an open hold sends nothing and leaves the hold as it was.
    @Test func withoutConsentACallLeavesTheHoldAsItWas() {
        var (holds, world, hold) = opened()
        world.consent = Self.withheld
        let action = holds.call(.step(Self.tab), hold: hold, now: .seconds(4), environment: world.environment)
        #expect(action.result == .failure(.permission(Self.withheld.refusal ?? "")))
        #expect(action.posts.isEmpty)
        #expect(world.log == ["consent"])
        #expect(holds.deadline == .seconds(10))
    }

    /// An ended target ends the hold. On the process route Koine sends nothing, and on the session route the release.
    @Test(arguments: [(HoldRoute.process, [HoldPost<ChordEvent>]()), (.session, [HoldPost(events: HoldTests.releaseControl, route: .session)])])
    func aCallThatFindsTheTargetEndedReportsEnded(route: HoldRoute, posts: [HoldPost<ChordEvent>]) throws {
        var (holds, world, hold) = opened(route: route)
        world.lookup = .gone
        let action = holds.call(.step(Self.tab), hold: hold, now: .seconds(4), environment: world.environment)
        let end = InteractionEnd(reason: .targetEnded, cleanup: .sent)
        #expect(try action.result.get() == HoldReceipt(outcome: .ended, hold: hold, end: end))
        #expect(action.posts == posts)
        #expect(world.log.last != "front", "the call stops at the target")
        #expect(holds.ledger.current == nil)
    }

    @Test func anUnreadableTargetFailsAndKeepsTheHold() {
        var (holds, world, hold) = opened()
        world.lookup = .unreadable("EPERM")
        let action = holds.call(.confirm, hold: hold, now: .seconds(4), environment: world.environment)
        #expect(action.result == .failure(.unreadable("EPERM")))
        #expect(action.posts.isEmpty)
        #expect(holds.ledger.current != nil)
    }

    /// A call at the deadline ends the hold as a cancel. It sends the cleanup of that end alone, and no event of the
    /// call. A call just before the deadline steps.
    @Test func aCallAtTheDeadlineEndsTheHoldWithInactive() throws {
        var (holds, world, hold) = opened(route: .session)
        let before = holds.call(.step(Self.tab), hold: hold, now: .seconds(10) - .nanoseconds(1), environment: world.environment)
        #expect(try before.result.get().outcome == .stepped)
        let at = holds.call(.confirm, hold: hold, now: .seconds(20) - .nanoseconds(1), environment: world.environment)
        let end = InteractionEnd(reason: .inactive, cleanup: .sent)
        #expect(try at.result.get() == HoldReceipt(outcome: .ended, hold: hold, end: end))
        #expect(
            at.posts == [
                HoldPost(events: Self.escapeHeld, route: .process(900)),
                HoldPost(events: Self.releaseControl, route: .session),
            ])
    }

    /// A late call before the timer event finds the deadline itself. It renews nothing and commits nothing.
    @Test(arguments: [HoldCall.renew, .confirm, .step(HoldTests.shiftTab)])
    func aLateCallBeforeTheTimerEndsTheHoldWithInactive(call: HoldCall) throws {
        var (holds, world, hold) = opened()
        _ = holds.call(.renew, hold: hold, now: .seconds(5), environment: world.environment)
        world.log = []
        let action = holds.call(call, hold: hold, now: .seconds(31), environment: world.environment)
        #expect(try action.result.get().end == InteractionEnd(reason: .inactive, cleanup: .sent))
        #expect(try action.result.get().outcome == .ended)
        #expect(
            action.posts == [
                HoldPost(events: Self.escapeHeld, route: .process(900)),
                HoldPost(events: Self.releaseControl, route: .process(900)),
            ])
        #expect(!world.log.contains("front"), "the deadline comes before the front app")
    }

    /// A call that reads another app in front, after the target has been in front, ends the hold as a cancel.
    @Test func aCallThatFindsAnotherFrontAppEndsTheHold() throws {
        var (holds, world, hold) = opened(route: .session)
        world.front = 500
        let action = holds.call(.confirm, hold: hold, now: .seconds(2), environment: world.environment)
        let end = InteractionEnd(reason: .frontAppChanged, cleanup: .sent)
        #expect(try action.result.get() == HoldReceipt(outcome: .ended, hold: hold, end: end))
        #expect(
            action.posts == [
                HoldPost(events: Self.escapeHeld, route: .process(900)),
                HoldPost(events: Self.releaseControl, route: .session),
            ])
    }

    /// A process hold on a target in the background ends by the other cases. A call that finds the target in front
    /// records it, and a later call with another app in front ends the hold.
    @Test func theFrontCaseAppliesOnlyAfterTheTargetHasBeenInFront() throws {
        var (holds, world, hold) = opened(route: .process, front: 500)
        let background = holds.call(.step(Self.tab), hold: hold, now: .seconds(1), environment: world.environment)
        #expect(try background.result.get().outcome == .stepped)
        world.front = 900
        _ = holds.call(.renew, hold: hold, now: .seconds(2), environment: world.environment)
        world.front = 500
        let changed = holds.call(.step(Self.tab), hold: hold, now: .seconds(3), environment: world.environment)
        #expect(try changed.result.get().end?.reason == .frontAppChanged)
    }

    /// When macOS does not create an event of the call, Koine sends nothing, keeps the hold and renews nothing.
    @Test func aCallWhoseEventsAreNotCreatedKeepsTheHold() {
        var (holds, world, hold) = opened()
        world.fails = { _ in true }
        let action = holds.call(.step(Self.tab), hold: hold, now: .seconds(4), environment: world.environment)
        #expect(action.result == .failure(.eventNotCreated))
        #expect(action.posts.isEmpty)
        #expect(holds.deadline == .seconds(10))
        #expect(holds.ledger.current != nil)
    }

    // MARK: How Koine ends a hold

    /// Another app comes to the front after the target was in front. Koine ends the hold as a cancel, and a later
    /// call reports the end.
    @Test func aChangeOfTheFrontAppEndsTheHoldAsACancel() throws {
        var (holds, world, hold) = opened(route: .session)
        let posts1 = holds.frontChanged(to: 900, environment: world.environment)
        #expect(posts1.isEmpty)
        let posts = holds.frontChanged(to: 500, environment: world.environment)
        #expect(
            posts == [
                HoldPost(events: Self.escapeHeld, route: .process(900)),
                HoldPost(events: Self.releaseControl, route: .session),
            ])
        let later = holds.call(.confirm, hold: hold, now: .seconds(1), environment: world.environment)
        #expect(
            try later.result.get()
                == HoldReceipt(outcome: .ended, hold: hold, end: InteractionEnd(reason: .frontAppChanged, cleanup: .sent)))
        #expect(later.posts.isEmpty)
    }

    @Test func aChangeOfTheFrontAppBeforeTheTargetWasInFrontKeepsTheHold() {
        var (holds, world, _) = opened(route: .process, front: 500)
        let posts2 = holds.frontChanged(to: 501, environment: world.environment)
        #expect(posts2.isEmpty)
        #expect(holds.ledger.current != nil)
        let posts3 = holds.frontChanged(to: 900, environment: world.environment)
        #expect(posts3.isEmpty)
        let posts4 = holds.frontChanged(to: 501, environment: world.environment)
        #expect(posts4.count == 2)
    }

    /// The timer ends the hold at the deadline, not before.
    @Test func theTimerEndsTheHoldAtTheDeadline() throws {
        var (holds, world, hold) = opened()
        let posts5 = holds.time(.seconds(9), environment: world.environment)
        #expect(posts5.isEmpty)
        #expect(holds.ledger.current != nil)
        let posts6 = holds.time(.seconds(10), environment: world.environment)
        #expect(posts6.count == 2)
        let later = holds.call(.renew, hold: hold, now: .seconds(11), environment: world.environment)
        #expect(try later.result.get().end == InteractionEnd(reason: .inactive, cleanup: .sent))
    }

    /// An ended target ends the hold. On the process route Koine sends nothing, and on the session route the release.
    @Test func anEndedTargetEndsTheHold() throws {
        var (process, world, hold) = opened(route: .process)
        let posts7 = process.targetEnded(pid: 901, environment: world.environment)
        #expect(posts7.isEmpty)
        #expect(process.ledger.current != nil)
        let posts8 = process.targetEnded(pid: 900, environment: world.environment)
        #expect(posts8.isEmpty)
        let later = process.call(.renew, hold: hold, now: .seconds(1), environment: world.environment)
        #expect(try later.result.get().end == InteractionEnd(reason: .targetEnded, cleanup: .sent))
        var (session, other, _) = opened(route: .session)
        let released = session.targetEnded(pid: 900, environment: other.environment)
        #expect(released == [HoldPost(events: Self.releaseControl, route: .session)])
    }

    /// An orderly stop ends the open hold as a cancel. With no open hold, it sends nothing.
    @Test func anOrderlyStopEndsTheHoldAsACancel() throws {
        var (holds, world, hold) = opened(route: .session)
        let stopped = holds.stop(environment: world.environment)
        #expect(
            stopped == [
                HoldPost(events: Self.escapeHeld, route: .process(900)),
                HoldPost(events: Self.releaseControl, route: .session),
            ])
        let later = holds.call(.renew, hold: hold, now: .seconds(1), environment: world.environment)
        #expect(try later.result.get().end == InteractionEnd(reason: .koineStopped, cleanup: .sent))
        let posts9 = holds.stop(environment: world.environment)
        #expect(posts9.isEmpty)
    }

    // MARK: The grant binding

    /// A revocation of the grant that started the hold ends it as a cancel: the cancel chord to the target, then the
    /// release by the route. A later call reports the end and its reason.
    @Test(arguments: [(HoldRoute.process, HoldPostRoute.process(900)), (.session, .session)])
    func aRevocationEndsTheHoldOfItsGrantAsACancel(route: HoldRoute, release: HoldPostRoute) throws {
        var (holds, world, hold) = opened(route: route)
        let posts = holds.grantEnded(Self.scope, environment: world.environment)
        #expect(
            posts == [
                HoldPost(events: Self.escapeHeld, route: .process(900)),
                HoldPost(events: Self.releaseControl, route: release),
            ])
        #expect(holds.ledger.current == nil)
        #expect(holds.deadline == nil)
        world.consent = PostingConsent(accessibility: false, posting: false)
        let later = holds.call(.confirm, hold: hold, now: .seconds(1), environment: world.environment)
        let end = InteractionEnd(reason: .grantRevoked, cleanup: .sent)
        #expect(try later.result.get() == HoldReceipt(outcome: .ended, hold: hold, end: end))
        #expect(later.posts.isEmpty)
    }

    /// A revocation of another grant sends nothing and leaves the hold open.
    @Test func aRevocationOfAnotherGrantKeepsTheHold() throws {
        var (holds, world, hold) = opened()
        let posts = holds.grantEnded(Self.otherScope, environment: world.environment)
        #expect(posts.isEmpty)
        #expect(world.log.isEmpty)
        let step = holds.call(.step(Self.tab), hold: hold, now: .seconds(1), environment: world.environment)
        #expect(try step.result.get().outcome == .stepped)
    }

    /// The notice comes first, and then a Start that dispatch admitted before the revocation. The Start finds its
    /// scope among the ended scopes. It reports `ENDED` with `GRANT_REVOKED`, and it creates and sends nothing.
    @Test func aNoticeBeforeAStartMakesTheStartReportEndedAndSendNothing() throws {
        var holds = Holds(run: Self.run)
        let world = World()
        let notice = holds.grantEnded(Self.scope, environment: world.environment)
        #expect(notice.isEmpty)
        #expect(world.log.isEmpty, "with no open hold, the notice reads nothing")
        let action = start(&holds, world)
        let end = InteractionEnd(reason: .grantRevoked, cleanup: .sent)
        let hold = "koine://input/hold/\(Self.run)/1"
        #expect(try action.result.get() == HoldReceipt(outcome: .ended, hold: hold, end: end))
        #expect(action.posts.isEmpty)
        #expect(world.log == ["consent", "lookup"])
        #expect(holds.ledger.current == nil)
        #expect(holds.deadline == nil)
        let later = holds.call(.cancel, hold: hold, now: .seconds(1), environment: world.environment)
        #expect(try later.result.get() == HoldReceipt(outcome: .ended, hold: hold, end: end))
        #expect(later.posts.isEmpty)
        // Another grant still starts a hold, with the next serial.
        let other = start(&holds, world, scope: Self.otherScope)
        #expect(try other.result.get() == HoldReceipt(outcome: .started, hold: "koine://input/hold/\(Self.run)/2", end: nil))
    }

    /// The Start comes first: it opens the hold and posts the press and the opening chord. The notice then ends that
    /// hold as a cancel, and the scope stays ended for a later Start.
    @Test func aStartBeforeTheNoticeOpensTheHoldAndTheNoticeEndsIt() throws {
        var holds = Holds(run: Self.run)
        let world = World()
        let started = start(&holds, world)
        #expect(try started.result.get().outcome == .started)
        #expect(started.posts.count == 2)
        let notice = holds.grantEnded(Self.scope, environment: world.environment)
        #expect(notice.count == 2)
        #expect(notice.first == HoldPost(events: Self.escapeHeld, route: .process(900)))
        let again = start(&holds, world)
        #expect(try again.result.get().end == InteractionEnd(reason: .grantRevoked, cleanup: .sent))
        #expect(try again.result.get().outcome == .ended)
        #expect(again.posts.isEmpty)
    }

    /// Without posting access at a revocation, Koine still posts what it can create, and the cleanup is unconfirmed.
    @Test func aRevocationWithoutConsentIsUnconfirmed() throws {
        var (holds, world, hold) = opened()
        world.consent = Self.withheld
        let posts = holds.grantEnded(Self.scope, environment: world.environment)
        #expect(posts.count == 2)
        let later = holds.call(.renew, hold: hold, now: .seconds(1), environment: world.environment)
        #expect(try later.result.get().end == InteractionEnd(reason: .grantRevoked, cleanup: .unconfirmed))
    }

    /// Without posting access at an end, Koine still posts what it can create, and the cleanup is unconfirmed.
    @Test func anEndWithoutConsentIsUnconfirmed() throws {
        var (holds, world, hold) = opened()
        world.consent = Self.withheld
        let posts10 = holds.time(.seconds(10), environment: world.environment)
        #expect(posts10.count == 2)
        world.consent = Self.granted
        let later = holds.call(.renew, hold: hold, now: .seconds(11), environment: world.environment)
        #expect(try later.result.get().end == InteractionEnd(reason: .inactive, cleanup: .unconfirmed))
    }

    /// A cancel chord posts whole or not at all. A release posts each event that macOS creates.
    @Test func anEndWithAMissingEventPostsTheRestAndIsUnconfirmed() throws {
        var (holds, world, hold) = opened(modifiers: [.control, .shift])
        world.fails = { $0.contains { $0.keyCode == 56 } }
        let posts = holds.stop(environment: world.environment)
        let both = Self.control | Self.shift
        #expect(
            posts == [
                HoldPost(events: [Self.down(53, both), Self.up(53, both)], route: .process(900)),
                HoldPost(events: [Self.up(59, 0)], route: .process(900)),
            ])
        let later = holds.call(.renew, hold: hold, now: .seconds(1), environment: world.environment)
        #expect(try later.result.get().end == InteractionEnd(reason: .koineStopped, cleanup: .unconfirmed))
        var (chordless, other, _) = opened()
        other.fails = { $0.contains { $0.keyCode == 53 } }
        let posts11 = chordless.stop(environment: other.environment)
        #expect(posts11 == [HoldPost(events: Self.releaseControl, route: .process(900))])
    }

    /// An end that Koine chooses leaves no open hold, so a new Start opens the next serial.
    @Test func aNewHoldStartsAfterAnEnd() throws {
        var (holds, world, _) = opened()
        _ = holds.stop(environment: world.environment)
        #expect(try start(&holds, world).result.get().hold == "koine://input/hold/\(Self.run)/2")
    }

    func opened(modifiers: [InputModifier]) -> (Holds, World, String) {
        var holds = Holds(run: Self.run)
        let world = World()
        let action = start(&holds, world, modifiers: modifiers)
        world.log = []
        return (holds, world, (try? action.result.get().hold ?? nil) ?? "")
    }
}
