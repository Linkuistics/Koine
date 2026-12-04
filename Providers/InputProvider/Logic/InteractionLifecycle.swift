/// The lifecycle of an interaction that lasts across requests (docs/specs/app-input.md, "The hold reference", "How
/// Koine ends a hold", "The inactivity bound" and "The grant binding"). It holds the reference, the inactivity bound,
/// the rule of the front app, the grant scopes and the kept ends. It names no type of the input provider, so the menus provider can compile this one file
/// under its own module name for context menus, as docs/adr/providers-own-interaction-lifecycles.md records. Nothing
/// here posts an event or reads the system: the provider passes each time as a plain duration on its continuous clock.

/// Why an interaction ended. The raw value is the GraphQL enum value.
enum InteractionEndReason: String, Equatable, Sendable {
    case confirmed = "CONFIRMED"
    case cancelled = "CANCELLED"
    case frontAppChanged = "FRONT_APP_CHANGED"
    case inactive = "INACTIVE"
    case grantRevoked = "GRANT_REVOKED"
    case targetEnded = "TARGET_ENDED"
    case koineStopped = "KOINE_STOPPED"
}

/// Whether Koine posted every event of an end. The raw value is the GraphQL enum value.
enum InteractionCleanup: String, Equatable, Sendable {
    /// Koine posted every event of the end. A post reports no result, so Koine cannot see whether the app received it.
    case sent = "SENT"
    /// Koine could not post every event of the end, or it cannot know whether it did.
    case unconfirmed = "UNCONFIRMED"
}

/// How an interaction ended.
struct InteractionEnd: Equatable, Sendable {
    let reason: InteractionEndReason
    let cleanup: InteractionCleanup
}

/// The remainder of a reference such as `koine://input/hold/<run>/<serial>`. The run is a random identifier that
/// Koine draws when it starts, as 32 lowercase hexadecimal digits. The serial counts the interactions of that run from
/// 1, with no leading zero. So one interaction has one reference.
struct InteractionReference: Equatable, Sendable {
    let run: String
    let serial: Int

    func uri(prefix: String) -> String { "\(prefix)\(run)/\(serial)" }

    static func isRun(_ text: some StringProtocol) -> Bool {
        text.utf8.count == 32 && text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    /// Nil unless `uri` is exactly a text that `uri(prefix:)` produces for some run and serial.
    static func parse(_ uri: String, prefix: String) -> InteractionReference? {
        guard uri.hasPrefix(prefix) else { return nil }
        let parts = uri.dropFirst(prefix.count).split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, isRun(parts[0]), let serial = Int(parts[1]), serial > 0 else { return nil }
        let reference = InteractionReference(run: String(parts[0]), serial: serial)
        guard reference.uri(prefix: prefix) == uri else { return nil }
        return reference
    }
}

/// The open interaction: what the provider needs for its cleanup, the process identifier of its target, the grant
/// scope of the request that opened it, its deadline, and whether its target has been the front app.
struct OpenInteraction<Interaction: Sendable>: Sendable {
    let serial: Int
    let interaction: Interaction
    let targetPid: Int32
    let scope: String
    var deadline: Duration
    var targetHasBeenFront: Bool
}

/// What a reference names, in the order of the resolution.
enum InteractionLookup<Interaction: Sendable>: Sendable {
    /// A malformed or wrong-kind reference.
    case malformed
    /// A reference of another run: an interaction that ended when Koine stopped.
    case earlierRun
    /// A serial of this run that Koine no longer keeps, or never issued.
    case unknown
    /// An interaction that ended, with its end.
    case ended(InteractionEnd)
    case open(OpenInteraction<Interaction>)
}

/// The interactions of one run: at most one open interaction, the ends of the latest 256, and the grant scopes that
/// ended in the run.
struct InteractionLedger<Interaction: Sendable>: Sendable {
    /// The inactivity bound: 10 seconds after the open or the last renewal.
    static var bound: Duration { .seconds(10) }

    /// How many ends Koine keeps.
    static var keptEnds: Int { 256 }

    let prefix: String
    let run: String
    private(set) var current: OpenInteraction<Interaction>?
    private var issued = 0
    private var ends: [Int: InteractionEnd] = [:]
    private var order: [Int] = []
    /// The scope of each grant that the host reported as ended in this run. The host refuses each later request of
    /// such a grant before dispatch. A request that dispatch admitted before the revocation can still arrive after
    /// the notice, and this set keeps it from opening an interaction.
    private var endedScopes: Set<String> = []

    init(prefix: String, run: String) {
        self.prefix = prefix
        self.run = run
    }

    /// Resolves a reference in the order of the contract. This read needs no consent.
    func lookup(_ uri: String) -> InteractionLookup<Interaction> {
        guard let reference = InteractionReference.parse(uri, prefix: prefix) else { return .malformed }
        guard reference.run == run else { return .earlierRun }
        if let current, current.serial == reference.serial { return .open(current) }
        if let end = ends[reference.serial] { return .ended(end) }
        return .unknown
    }

    /// Opens an interaction with the grant scope of its request, starts its bound and records whether its target is
    /// the front app. It returns the reference. The caller ends the open interaction first.
    mutating func open(
        _ interaction: Interaction, targetPid: Int32, frontPid: Int32?, scope: String, now: Duration
    ) -> String {
        precondition(current == nil, "one open interaction")
        issued += 1
        current = OpenInteraction(
            serial: issued, interaction: interaction, targetPid: targetPid, scope: scope, deadline: now + Self.bound,
            targetHasBeenFront: frontPid == targetPid
        )
        return InteractionReference(run: run, serial: issued).uri(prefix: prefix)
    }

    /// Issues a reference for an interaction that ended before it opened, and keeps its end. It returns the
    /// reference.
    mutating func record(_ end: InteractionEnd) -> String {
        issued += 1
        keep(end, of: issued)
        return InteractionReference(run: run, serial: issued).uri(prefix: prefix)
    }

    /// Whether the host reported the grant of this scope as ended in this run. An empty scope names no grant, so it
    /// never ended.
    func hasEnded(scope: String) -> Bool {
        !scope.isEmpty && endedScopes.contains(scope)
    }

    /// The host reported that the grant of this scope ended. The ledger keeps the scope for the run. It returns true
    /// when the open interaction has this scope, which ends the interaction. An empty scope names no grant.
    mutating func grantEnded(_ scope: String) -> Bool {
        guard !scope.isEmpty else { return false }
        endedScopes.insert(scope)
        return current?.scope == scope
    }

    mutating func renew(now: Duration) {
        current?.deadline = now + Self.bound
    }

    /// Whether the bound of the open interaction has passed. The deadline itself has passed.
    func expired(at now: Duration) -> Bool {
        guard let current else { return false }
        return now >= current.deadline
    }

    /// The rule of the front app. When the target is in front, it records that the target has been in front. It
    /// returns true when another app is in front after that, which ends the interaction. No front app is not another
    /// app.
    mutating func frontApp(_ pid: Int32?) -> Bool {
        guard let open = current, let pid else { return false }
        if pid == open.targetPid {
            current?.targetHasBeenFront = true
            return false
        }
        return open.targetHasBeenFront
    }

    /// Ends the open interaction and keeps its end. Without an open interaction, it does nothing.
    mutating func end(_ end: InteractionEnd) {
        guard let open = current else { return }
        current = nil
        keep(end, of: open.serial)
    }

    private mutating func keep(_ end: InteractionEnd, of serial: Int) {
        ends[serial] = end
        order.append(serial)
        if order.count > Self.keptEnds { ends[order.removeFirst()] = nil }
    }
}
