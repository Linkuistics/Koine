import Testing

@testable import MenusProviderLogic

/// The one deadline of a read. The contract is "Reading" in docs/specs/app-menus.md.
struct ReadDeadlineTests {
    static let start = ContinuousClock.now
    static let deadline = ReadDeadline(start: start)

    static func timeout(after milliseconds: Int, cancelled: Bool = false) -> Float? {
        deadline.callTimeout(at: start + .milliseconds(milliseconds), cancelled: cancelled)
    }

    /// Each call has a timeout of 2 s, or the time left before the deadline when that is less.
    @Test func eachCallHasTwoSecondsOrTheTimeLeft() {
        #expect(Self.timeout(after: 0) == 2)
        #expect(Self.timeout(after: 1_999) == 2)
        #expect(Self.timeout(after: 3_000) == 1)
        #expect(Self.timeout(after: 3_900).map { abs($0 - 0.1) < 0.0001 } == true)
    }

    /// No call starts at or after the deadline, 4 s after the read starts. A timeout of 0 would give the element the
    /// global timeout of the process, so the deadline gives no call at all.
    @Test(arguments: [4_000, 4_001, 5_000, 60_000])
    func noCallStartsAfterTheDeadline(milliseconds: Int) {
        #expect(Self.timeout(after: milliseconds) == nil)
    }

    @Test func noCallStartsAfterCancellation() {
        #expect(Self.timeout(after: 0, cancelled: true) == nil)
        #expect(Self.timeout(after: 1_000, cancelled: true) == nil)
    }

    /// Every timeout that the deadline gives is more than 0 and at most 2 s.
    @Test func everyTimeoutIsPositiveAndAtMostTheCallLimit() {
        for milliseconds in stride(from: 0, to: 4_000, by: 7) {
            let timeout = Self.timeout(after: milliseconds)
            #expect(timeout.map { $0 > 0 && $0 <= 2 } == true, "\(milliseconds) ms")
        }
    }
}

/// The order of the steps of a read. The contract is "Reading" in docs/specs/app-menus.md.
struct MenuReadTests {
    static let koine = KoineIdentity(pid: 400, bundleIdentifier: "dev.antony.Koine")
    static let process = ProcessIncarnation(pid: 812, startMicroseconds: 7)
    static let reference = "koine://menus/target/812/7"
    static let textEdit = AppFacts(localizedName: "TextEdit", executableName: nil, bundleIdentifier: "com.apple.TextEdit")

    /// What each step was asked, so a test can see which steps ran.
    final class Calls {
        var lookups = 0
        var walks = 0
    }

    static func read(
        _ reference: String = reference, kind: ReadKind = .appMenuBar, consent: Bool = true,
        lookup: TargetLookup = .live(app: textEdit),
        walk: Result<WalkResult<String>, ReadFailure> = .success(.bar([Tree.file])), calls: Calls = Calls()
    ) -> Result<(process: ProcessIncarnation, snapshot: Snapshot<String>), ReadFailure> {
        MenuRead.perform(
            reference: reference, kind: kind, koine: koine, consent: { consent },
            lookup: { _ in calls.lookups += 1; return lookup },
            walk: { _ in calls.walks += 1; return walk })
    }

    static func status(_ result: Result<(process: ProcessIncarnation, snapshot: Snapshot<String>), ReadFailure>)
        -> ReadStatus?
    {
        guard case .success(let read) = result else { return nil }
        return read.snapshot.status
    }

    static func failure(_ result: Result<(process: ProcessIncarnation, snapshot: Snapshot<String>), ReadFailure>)
        -> ReadFailure?
    {
        guard case .failure(let failure) = result else { return nil }
        return failure
    }

    /// Without consent, the read reads nothing, not even the target.
    @Test func withoutConsentNothingIsRead() {
        let calls = Calls()
        #expect(Self.failure(Self.read(consent: false, calls: calls)) == .permission)
        #expect(calls.lookups == 0 && calls.walks == 0)
    }

    @Test(arguments: ["koine://input/target/812/7", "koine://menus/target/0812/7", "koine://desktop/application/812/7"])
    func aMalformedOrWrongKindReferenceIsUnavailable(reference: String) {
        let calls = Calls()
        #expect(Self.failure(Self.read(reference, calls: calls)) == .unavailable(MenuRead.malformed))
        #expect(calls.lookups == 0 && calls.walks == 0)
    }

    /// The Koine process is refused before any lookup, and nothing is walked.
    @Test func theKoineProcessIsProtectedBeforeTheLookup() {
        let calls = Calls()
        let result = Self.read("koine://menus/target/400/7", calls: calls)
        #expect(Self.status(result) == .protectedTarget)
        #expect(calls.lookups == 0 && calls.walks == 0)
    }

    /// An app with the bundle identifier of Koine is refused after the lookup, before the walk.
    @Test func anAppWithTheBundleIdentifierOfKoineIsProtected() {
        let calls = Calls()
        let koine = AppFacts(localizedName: "Koine", executableName: nil, bundleIdentifier: "dev.antony.Koine")
        #expect(Self.status(Self.read(lookup: .live(app: koine), calls: calls)) == .protectedTarget)
        #expect(calls.lookups == 1 && calls.walks == 0)
    }

    @Test func anEndedProcessOrAProcessThatIsNotAnAppIsUnavailable() {
        let calls = Calls()
        #expect(Self.failure(Self.read(lookup: .gone, calls: calls)) == .unavailable(MenuRead.gone))
        #expect(Self.failure(Self.read(lookup: .live(app: nil), calls: calls)) == .unavailable(MenuRead.notAnApp))
        #expect(Self.failure(Self.read(lookup: .unreadable("EIO"), calls: calls)) == .unreadable("EIO"))
        #expect(calls.walks == 0)
    }

    @Test func anAppWithoutAMenuBarHasNoList() {
        let result = Self.read(walk: .success(.noMenuBar))
        #expect(Self.status(result) == .noMenuBar)
        if case .success(let read) = result { #expect(read.snapshot.menus.isEmpty) }
    }

    /// A failed walk fails the read, with no partial list.
    @Test func aFailedWalkFailsTheRead() {
        let failure = ReadFailure.failed("The read did not finish within 4 s. Read again.")
        #expect(Self.failure(Self.read(walk: .failure(failure))) == failure)
    }

    @Test func aReadOfALiveAppSplitsTheAppleMenuByTheKindOfRead() {
        let app = Self.read(walk: .success(.bar([Tree.file])))
        #expect(Self.status(app) == .read)
        let apple = Self.read(kind: .appleMenu, walk: .success(.bar([Tree.apple])))
        #expect(Self.status(apple) == .read)
        let misplaced = Self.read(walk: .success(.bar([Tree.file, Tree.apple])))
        #expect(Self.status(misplaced) == .misplacedAppleMenu)
        if case .success(let read) = app { #expect(read.process == Self.process) }
    }
}
