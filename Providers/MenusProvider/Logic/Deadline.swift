/// The one deadline of a read (docs/specs/app-menus.md, "Reading"). The engine answers each request after 5 s and
/// gives a provider no deadline, and a call that is in native code continues after the engine cancels the request.
/// So the provider bounds its own walk. The deadline is 4 s after the provider starts the read. Before each
/// Accessibility call, the provider sets the messaging timeout of the element to 2 s, or to the time left when that is
/// less. It starts no call after the deadline or after cancellation.
struct ReadDeadline: Sendable {
    static let span: Duration = .seconds(4)
    static let callLimit: Duration = .seconds(2)

    let start: ContinuousClock.Instant

    init(start: ContinuousClock.Instant) { self.start = start }

    /// The messaging timeout in seconds for a call that starts at `now`. Nil when the read must start no call: at or
    /// after the deadline, or after cancellation. Never 0, because 0 gives the element the global timeout of the
    /// process (AXUIElement.h, `AXUIElementSetMessagingTimeout`).
    func callTimeout(at now: ContinuousClock.Instant, cancelled: Bool) -> Float? {
        guard !cancelled else { return nil }
        let left = start + Self.span - now
        guard left > .zero else { return nil }
        let timeout = Float(Self.seconds(min(left, Self.callLimit)))
        return timeout > 0 ? timeout : nil
    }

    private static func seconds(_ duration: Duration) -> Double {
        let (seconds, attoseconds) = duration.components
        return Double(seconds) + Double(attoseconds) / 1e18
    }
}
