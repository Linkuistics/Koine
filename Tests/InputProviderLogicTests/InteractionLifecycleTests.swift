import Testing

@testable import InputProviderLogic

/// The lifecycle of an interaction that lasts across requests: its reference, its inactivity bound, the rule of the
/// front app, the grant scopes and the kept ends. The contract is "The hold reference", "The inactivity bound", "How
/// Koine ends a hold" and "The grant binding" in docs/specs/app-input.md. Nothing here posts an event or reads the
/// system.
struct InteractionLifecycleTests {
    static let prefix = "koine://input/hold/"
    static let run = "0123456789abcdef0123456789abcdef"
    static let other = "fedcba9876543210fedcba9876543210"
    static let scope = "00112233445566778899aabbccddeeff"

    func ledger() -> InteractionLedger<String> { InteractionLedger(prefix: Self.prefix, run: Self.run) }

    // MARK: The reference

    @Test func aReferenceNamesTheRunAndTheSerial() {
        let reference = InteractionReference(run: Self.run, serial: 7)
        #expect(reference.uri(prefix: Self.prefix) == "koine://input/hold/0123456789abcdef0123456789abcdef/7")
        #expect(InteractionReference.parse(reference.uri(prefix: Self.prefix), prefix: Self.prefix) == reference)
    }

    /// One hold has one reference: no leading zero, no sign, no upper case, and nothing more.
    @Test(arguments: [
        "koine://input/hold/0123456789abcdef0123456789abcdef/07",
        "koine://input/hold/0123456789abcdef0123456789abcdef/0",
        "koine://input/hold/0123456789abcdef0123456789abcdef/-1",
        "koine://input/hold/0123456789abcdef0123456789abcdef/+1",
        "koine://input/hold/0123456789abcdef0123456789abcdef/1/2",
        "koine://input/hold/0123456789abcdef0123456789abcdef/",
        "koine://input/hold/0123456789ABCDEF0123456789abcdef/1",
        "koine://input/hold/0123456789abcdef0123456789abcde/1",
        "koine://input/hold/0123456789abcdef0123456789abcdefa/1",
        "koine://input/hold//1",
        "koine://input/target/900/1764300000000001",
        "koine://menus/hold/0123456789abcdef0123456789abcdef/1",
        "",
    ])
    func aTextOfAnotherFormIsNoReference(text: String) {
        #expect(InteractionReference.parse(text, prefix: Self.prefix) == nil)
    }

    @Test func aRunIsThirtyTwoLowerCaseHexadecimalDigits() {
        #expect(InteractionReference.isRun(Self.run))
        #expect(!InteractionReference.isRun(Self.run.uppercased()))
        #expect(!InteractionReference.isRun(String(Self.run.dropLast())))
        #expect(!InteractionReference.isRun(Self.run + "0"))
        #expect(!InteractionReference.isRun("g123456789abcdef0123456789abcdef"))
    }

    // MARK: The lookup

    /// The order of the resolution: a malformed reference, a reference of another run, a serial that Koine never
    /// issued, an ended hold and the open hold.
    @Test func aLookupResolvesInTheOrderOfTheContract() {
        var ledger = ledger()
        #expect(ledger.lookup("koine://input/hold/x/1").isMalformed)
        #expect(ledger.lookup("koine://input/hold/\(Self.other)/1").isEarlierRun)
        #expect(ledger.lookup("koine://input/hold/\(Self.run)/1").isUnknown)
        let first = ledger.open("first", targetPid: 900, frontPid: 900, scope: Self.scope, now: .zero)
        #expect(first == "koine://input/hold/\(Self.run)/1")
        #expect(ledger.lookup(first).openInteraction?.interaction == "first")
        #expect(ledger.lookup("koine://input/hold/\(Self.run)/2").isUnknown)
        ledger.end(InteractionEnd(reason: .confirmed, cleanup: .sent))
        #expect(ledger.current == nil)
        #expect(ledger.lookup(first).endedWith == InteractionEnd(reason: .confirmed, cleanup: .sent))
        let second = ledger.open("second", targetPid: 900, frontPid: nil, scope: Self.scope, now: .zero)
        #expect(second == "koine://input/hold/\(Self.run)/2")
    }

    /// Koine keeps the end of the latest 256 holds. An older serial is a serial that Koine no longer keeps.
    @Test func theLedgerKeepsTheLatest256Ends() {
        var ledger = ledger()
        var references: [String] = []
        for _ in 0..<257 {
            references.append(ledger.open("hold", targetPid: 900, frontPid: nil, scope: Self.scope, now: .zero))
            ledger.end(InteractionEnd(reason: .cancelled, cleanup: .sent))
        }
        #expect(ledger.lookup(references[0]).isUnknown)
        #expect(ledger.lookup(references[1]).endedWith?.reason == .cancelled)
        #expect(ledger.lookup(references[256]).endedWith?.reason == .cancelled)
    }

    // MARK: The bound

    /// The bound is 10 seconds after the open or the last renewal. The deadline itself has passed.
    @Test func theBoundPassesAtTheDeadline() {
        var ledger = ledger()
        _ = ledger.open("hold", targetPid: 900, frontPid: nil, scope: Self.scope, now: .seconds(5))
        #expect(ledger.current?.deadline == .seconds(15))
        #expect(!ledger.expired(at: .seconds(15) - .nanoseconds(1)))
        #expect(ledger.expired(at: .seconds(15)))
        ledger.renew(now: .seconds(12))
        #expect(ledger.current?.deadline == .seconds(22))
        #expect(!ledger.expired(at: .seconds(21)))
        #expect(ledger.expired(at: .seconds(23)))
    }

    @Test func noInteractionMeansNoDeadline() {
        let ledger = ledger()
        #expect(!ledger.expired(at: .seconds(1_000)))
        #expect(ledger.current?.deadline == nil)
    }

    // MARK: The front rule

    /// The front case applies only after the target has been in front.
    @Test func aChangeOfTheFrontAppEndsOnlyAfterTheTargetWasInFront() {
        var ledger = ledger()
        _ = ledger.open("hold", targetPid: 900, frontPid: 500, scope: Self.scope, now: .zero)
        #expect(ledger.current?.targetHasBeenFront == false)
        let ends1 = ledger.frontApp(500)
        #expect(!ends1, "the target was never in front")
        let ends2 = ledger.frontApp(nil)
        #expect(!ends2)
        let ends3 = ledger.frontApp(900)
        #expect(!ends3)
        #expect(ledger.current?.targetHasBeenFront == true)
        let ends4 = ledger.frontApp(nil)
        #expect(!ends4, "no front app is not another app")
        let ends5 = ledger.frontApp(500)
        #expect(ends5)
    }

    // MARK: The grant scopes

    /// A notice for the scope of the open interaction ends it. The ledger keeps the scope for the run, whether or not
    /// an interaction had it.
    @Test func aNoticeEndsOnlyTheInteractionOfItsScopeAndKeepsTheScope() {
        var ledger = ledger()
        _ = ledger.open("hold", targetPid: 900, frontPid: nil, scope: Self.scope, now: .zero)
        #expect(ledger.current?.scope == Self.scope)
        let other = ledger.grantEnded(Self.other)
        #expect(!other, "another scope leaves the interaction open")
        #expect(ledger.hasEnded(scope: Self.other))
        #expect(!ledger.hasEnded(scope: Self.scope))
        let own = ledger.grantEnded(Self.scope)
        #expect(own)
        #expect(ledger.hasEnded(scope: Self.scope))
        ledger.end(InteractionEnd(reason: .grantRevoked, cleanup: .sent))
        let again = ledger.grantEnded(Self.scope)
        #expect(!again, "no interaction is open")
        #expect(ledger.hasEnded(scope: Self.scope))
    }

    /// An empty scope names no grant. A notice with it keeps nothing, and it never counts as ended.
    @Test func anEmptyScopeNamesNoGrant() {
        var ledger = ledger()
        _ = ledger.open("hold", targetPid: 900, frontPid: nil, scope: "", now: .zero)
        let ends = ledger.grantEnded("")
        #expect(!ends)
        #expect(!ledger.hasEnded(scope: ""))
        #expect(ledger.current != nil)
    }

    /// An interaction that ended before it opened takes the next serial and keeps its end. It opens nothing.
    @Test func aRecordedEndTakesTheNextSerial() {
        var ledger = ledger()
        let end = InteractionEnd(reason: .grantRevoked, cleanup: .sent)
        let recorded = ledger.record(end)
        #expect(recorded == "koine://input/hold/\(Self.run)/1")
        #expect(ledger.current == nil)
        #expect(ledger.lookup(recorded).endedWith == end)
        let next = ledger.open("hold", targetPid: 900, frontPid: nil, scope: Self.scope, now: .zero)
        #expect(next == "koine://input/hold/\(Self.run)/2")
    }

    @Test func aTargetInFrontAtTheOpenHasBeenInFront() {
        var ledger = ledger()
        _ = ledger.open("hold", targetPid: 900, frontPid: 900, scope: Self.scope, now: .zero)
        #expect(ledger.current?.targetHasBeenFront == true)
        let ends6 = ledger.frontApp(501)
        #expect(ends6)
    }
}

extension InteractionLookup {
    var isMalformed: Bool { if case .malformed = self { true } else { false } }
    var isEarlierRun: Bool { if case .earlierRun = self { true } else { false } }
    var isUnknown: Bool { if case .unknown = self { true } else { false } }
    var endedWith: InteractionEnd? { if case .ended(let end) = self { end } else { nil } }
    var openInteraction: OpenInteraction<Interaction>? { if case .open(let open) = self { open } else { nil } }
}
