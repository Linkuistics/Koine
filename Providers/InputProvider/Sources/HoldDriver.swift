import AppKit
import ApplicationServices
import Foundation

/// The native part of holds (docs/specs/app-input.md, "The hold logic and its seam"). It owns every effect and every
/// source of change: it reads the consent, resolves targets, observes `NSWorkspace`, runs the timer and posts the
/// events. It feeds each call and each change to `Holds` in one turn of the main actor, and it makes the posts that
/// the logic returns in the same turn. So an end never interleaves with the events of a call.
@MainActor
final class HoldDriver {
    private var holds: Holds
    /// The origin of the provider's times. A continuous clock never runs backwards, and it counts the time while the
    /// Mac sleeps, so the inactivity bound counts it too.
    /// https://developer.apple.com/documentation/swift/continuousclock
    private let origin: ContinuousClock.Instant
    private var observers: [any NSObjectProtocol] = []
    private var timer: Task<Void, Never>?

    /// The run is 32 random lowercase hexadecimal digits, drawn once for each run of Koine. A reference of another run
    /// is a hold that ended when Koine stopped.
    nonisolated init() {
        var generator = SystemRandomNumberGenerator()
        let run = (0..<16).map { _ in String(UInt8.random(in: 0...255, using: &generator), radix: 16) }
            .map { $0.count == 1 ? "0" + $0 : $0 }.joined()
        holds = Holds(run: run)
        origin = .now
    }

    private var now: Duration { origin.duration(to: .now) }

    /// The reads and the event creation, each called only at its step of the logic.
    private var environment: HoldEnvironment<CGEvent> {
        HoldEnvironment(
            consent: { InputProvider.postingConsent() },
            lookup: { InputProvider.lookup($0) },
            front: { NSWorkspace.shared.frontmostApplication?.processIdentifier },
            create: { InputProvider.events($0) }
        )
    }

    // MARK: Calls

    func start(
        target: String, modifiers: [InputModifier], opening: HoldChord, cancel: HoldChord, route: HoldRoute,
        scope: String, koine: KoineIdentity
    ) -> Result<HoldReceipt, HoldFailure> {
        let action = holds.start(
            target: target, modifiers: modifiers, opening: opening, cancel: cancel, route: route, scope: scope,
            koine: koine, now: now, environment: environment
        )
        return apply(action)
    }

    func call(_ call: HoldCall, hold: String) -> Result<HoldReceipt, HoldFailure> {
        apply(holds.call(call, hold: hold, now: now, environment: environment))
    }

    private func apply(_ action: HoldAction<CGEvent>) -> Result<HoldReceipt, HoldFailure> {
        post(action.posts)
        schedule()
        return action.result
    }

    // MARK: Ends that Koine chooses

    /// Observes the activations and the terminations of apps. Each notice arrives on the main queue.
    /// https://developer.apple.com/documentation/appkit/nsworkspace/didactivateapplicationnotification
    /// https://developer.apple.com/documentation/appkit/nsworkspace/didterminateapplicationnotification
    func observe() {
        guard observers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        observers = [
            center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) {
                [weak self] note in
                let pid = Self.app(note)
                MainActor.assumeIsolated { self?.frontChanged(to: pid) }
            },
            center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) {
                [weak self] note in
                guard let pid = Self.app(note) else { return }
                MainActor.assumeIsolated { self?.targetEnded(pid: pid) }
            },
        ]
    }

    /// The process identifier of the app that a workspace notice names.
    private nonisolated static func app(_ note: Notification) -> Int32? {
        (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
    }

    private func frontChanged(to pid: Int32?) {
        post(holds.frontChanged(to: pid, environment: environment))
        schedule()
    }

    private func targetEnded(pid: Int32) {
        post(holds.targetEnded(pid: pid, environment: environment))
        schedule()
    }

    /// The host committed the revocation of the grant of this scope. It ends the open hold of that scope as a cancel.
    func grantEnded(_ scope: String) {
        post(holds.grantEnded(scope, environment: environment))
        schedule()
    }

    /// Koine quits in order: it ends the open hold as a cancel, and then it stops watching.
    func stop() {
        post(holds.stop(environment: environment))
        timer?.cancel()
        timer = nil
        let center = NSWorkspace.shared.notificationCenter
        for observer in observers { center.removeObserver(observer) }
        observers = []
    }

    /// One timer on the main actor, for the deadline of the open hold. Each call and each end sets it again. The logic
    /// compares the time with the deadline, so an early or a late wake is harmless.
    private func schedule() {
        timer?.cancel()
        timer = nil
        guard let deadline = holds.deadline else { return }
        let instant = origin.advanced(by: deadline)
        timer = Task { @MainActor [weak self] in
            do { try await Task.sleep(until: instant, clock: .continuous) } catch { return }
            self?.fire()
        }
    }

    private func fire() {
        post(holds.time(now, environment: environment))
        schedule()
    }

    // MARK: Posts

    /// Each list of events goes in order to its route, with no test between the events. A post to a process enters
    /// before the taps of that process. A post at the HID event tap reaches the front app and the session keyboard
    /// state, as Modaliser's `KeystrokeEmitter` posts a held modifier.
    /// https://developer.apple.com/documentation/coregraphics/cgevent/posttopid(_:)
    /// https://developer.apple.com/documentation/coregraphics/cgevent/post(tap:)
    private func post(_ posts: [HoldPost<CGEvent>]) {
        for post in posts {
            for event in post.events {
                switch post.route {
                case .process(let pid): event.postToPid(pid)
                case .session: event.post(tap: .cghidEventTap)
                }
            }
        }
    }
}
