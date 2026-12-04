import Foundation

/// What a field requires of the principal, by schema coordinate.
enum FieldAuthority: Sendable {
    /// Any admitted principal: an active grant or the local console.
    case admitted
    case capability(String)
    /// An admitted principal, or the status-only principal of a request that
    /// was not approved. Only `koineGrantRequest` and what it returns use it.
    case requestStatus
    /// The anonymous principal and no other. The engine has already held its
    /// operation to the single `koineRequestGrant` action.
    case anonymousEnrollment
}

/// A refusal or failure with the contract's machine-readable classification.
struct DomainError: Error {
    enum Kind: String {
        case permission, failed, unavailable
        case unknownProvider = "unknown-provider"
    }

    let kind: Kind
    let message: String
    var requiredCapability: String?
    /// With `requiredCapability`, and only for a field that declares additional
    /// requirements: every capability the denied action needs, in the order the
    /// engine checks them, so one adequate grant can be requested.
    var requiredCapabilities: [String]?
    /// The platform consent Koine lacks; makes a permission error an
    /// `os-permission` one.
    var osPermission: String?
    /// Tells apart the grant-request outcomes that share a `kind`
    /// (docs/specs/machine.md, "Management authority and surface").
    var reason: Reason?
    /// With `alreadyDecided`: the state the request is in.
    var requestState: GrantRequestState?

    enum Reason: String {
        case alreadyDecided = "already-decided"
        case invalidSubset = "invalid-subset"
        case enrollmentConflict = "enrollment-conflict"
        case credentialInUse = "credential-in-use"
        case pendingRequestLimit = "pending-request-limit"
    }

    /// Every terminal state alike: the manager learns which, and nothing moves.
    static func alreadyDecided(_ state: GrantRequestState) -> DomainError {
        DomainError(
            kind: .failed, message: "This request has already been decided.",
            reason: .alreadyDecided, requestState: state
        )
    }

    static func capabilityDenied(_ capability: String?) -> DomainError {
        DomainError(
            kind: .permission,
            message: capability.map { "This operation requires the \($0) capability." }
                ?? "This operation requires an active grant.",
            requiredCapability: capability
        )
    }

    static let enrollmentIsAnonymous = DomainError(
        kind: .permission,
        message: "koineRequestGrant is anonymous enrollment: send it without credentials, "
            + "as the only root action of its operation."
    )

    static func osPermissionMissing(_ permission: String, message: String) -> DomainError {
        DomainError(kind: .permission, message: message, osPermission: permission)
    }

    /// Echoes the reference the caller supplied, which discloses nothing.
    static func unknownProvider(_ reference: String) -> DomainError {
        DomainError(kind: .unknownProvider, message: "No provider is registered for \(reference).")
    }

    static func unavailable(_ message: String) -> DomainError {
        DomainError(kind: .unavailable, message: message)
    }

    static func failed(_ message: String) -> DomainError {
        DomainError(kind: .failed, message: message)
    }
}

/// A provider refused an argument as no value of its own type. It is input
/// coercion the host could not perform itself, so the error carries a path and
/// no domain classification (docs/specs/machine.md, "Errors and partial data").
struct InputCoercionError: Error {
    let message: String
}

/// The single place a principal's current authority is read, and the single
/// place it is withdrawn. Grants are looked up live on every check, so nothing
/// authenticated earlier is remembered.
///
/// This is the serialized authority boundary of docs/specs/machine.md,
/// "Mutation preflight and revocation": admission checks and the revocation
/// commit take one lock, so they are totally ordered. A check that precedes a
/// revocation admits an action that may finish; one that follows it refuses.
///
/// The boundary also keeps the grant scope of each grant that it admitted in
/// this run (docs/specs/machine.md, "Grant-bound lifetimes"). It draws the scope
/// in the critical section of the admission check, and a revocation reads it in
/// the critical section of its commit. So the scope that a revocation returns is
/// the scope of every request that the boundary admitted before that commit.
final class Authority: @unchecked Sendable {
    private let store: any GrantStore
    private let policy: RequestPolicy
    private let now: TimeSource
    private let boundary = NSLock()
    /// The scope of each grant that had an admission in this run, by grant
    /// identifier. Read and written only while `boundary` is held.
    private var scopes: [String: String] = [:]

    init(store: any GrantStore, policy: RequestPolicy, now: @escaping TimeSource) {
        self.store = store
        self.policy = policy
        self.now = now
    }

    /// The stored request as it stands now: expired when its lifetime has
    /// passed, nil when its status is past retention. Every read of a request
    /// that is served or decided on goes through here.
    func standing(_ request: GrantRequestRecord) -> GrantRequestRecord? {
        request.standing(at: now(), under: policy)
    }

    /// Stores a new pending request, or answers an identical retry with the
    /// request the digest was first submitted with, whatever has been decided
    /// since, so a lost response cannot split the identity. The count and the
    /// insert are inside the boundary, so the cap cannot be raced past; a retry
    /// stores nothing and is answered at the cap too.
    func enrol(
        clientLabel: String, requestedCapabilities: [String], credentialDigest: String,
        comparisonCode: String
    ) throws -> GrantRequestRecord {
        try boundary.withLock {
            let credentialInUse = DomainError(
                kind: .failed, message: "This credential has already been used.",
                reason: .credentialInUse
            )
            let stored: [GrantRequestRecord]
            do { stored = try store.requests() } catch {
                throw DomainError.failed("The grant store is unavailable.")
            }
            let original = stored.first {
                Credential.constantTimeEqual($0.credentialDigest, credentialDigest)
            }
            if let original {
                // Past retention there is no receipt left to repeat, and the
                // digest is still taken.
                guard let original = standing(original) else { throw credentialInUse }
                guard original.clientLabel == clientLabel,
                    Set(original.requestedCapabilities) == Set(requestedCapabilities)
                else {
                    throw DomainError(
                        kind: .failed,
                        message: "This credential was submitted with a different label or capabilities.",
                        reason: .enrollmentConflict
                    )
                }
                return original
            }
            let pending = stored.filter { standing($0)?.state == .pending }.count
            guard pending < policy.maximumPendingRequests else {
                throw DomainError(
                    kind: .failed,
                    message: "Too many grant requests are waiting for a decision.",
                    reason: .pendingRequestLimit
                )
            }
            let request = GrantRequestRecord(
                id: UUID().uuidString.lowercased(), clientLabel: clientLabel,
                requestedCapabilities: requestedCapabilities, credentialDigest: credentialDigest,
                comparisonCode: comparisonCode, state: .pending, grantId: nil, submittedAt: now()
            )
            do { try store.insertRequest(request) } catch GrantStoreError.duplicateDigest {
                // No request has it, so a grant no request produced does.
                throw credentialInUse
            } catch {
                throw DomainError.failed("The request could not be stored.")
            }
            return request
        }
    }

    /// Commits the revocation durably, inside the boundary, before returning.
    /// Nil when no grant has this ID. A store failure throws and revokes nothing.
    /// The scope is the grant scope of this run, which the caller passes to each
    /// provider after the commit. It is nil when the grant had no admission in
    /// this run, or when an earlier revocation already returned it, so one
    /// revocation returns a scope at most once.
    func revoke(grantId: String) throws -> (grant: GrantRecord?, scope: String?) {
        try boundary.withLock {
            let revoked = try store.revoke(id: grantId)
            guard revoked != nil else { return (nil, nil) }
            return (revoked, scopes.removeValue(forKey: grantId))
        }
    }

    /// Approval is an authority change, so it is ordered against every
    /// admission like revocation. The request and the grant change in one
    /// durable commit; every refusal leaves both untouched.
    func approve(requestId: String, capabilities: [String]) throws -> GrantRecord {
        try boundary.withLock {
            let request = try pendingRequest(id: requestId)
            let outside = capabilities.filter { !request.requestedCapabilities.contains($0) }
            guard outside.isEmpty else {
                throw DomainError(
                    kind: .failed,
                    message: "Not among the requested capabilities: \(outside.joined(separator: ", ")).",
                    reason: .invalidSubset
                )
            }
            let grant = GrantRecord(
                id: UUID().uuidString.lowercased(), clientLabel: request.clientLabel,
                capabilities: Array(Set(capabilities)).sorted(),
                credentialDigest: request.credentialDigest, state: .active
            )
            do {
                guard try store.approve(requestId: requestId, as: grant, at: now()) else {
                    // The store saw another state than the one read above.
                    _ = try pendingRequest(id: requestId)
                    throw DomainError.failed("The approval could not be stored.")
                }
            } catch GrantStoreError.duplicateDigest {
                throw DomainError(
                    kind: .failed, message: "This request's credential already belongs to a grant.",
                    reason: .credentialInUse
                )
            } catch let refusal as DomainError {
                throw refusal
            } catch {
                throw DomainError.failed("The approval could not be stored.")
            }
            return grant
        }
    }

    /// Denial ends a requester's prospects, so it is ordered like approval.
    /// Returns the request as denied: nothing of it but its state ever changes.
    /// Every refusal leaves it untouched.
    func deny(requestId: String) throws -> GrantRequestRecord {
        try boundary.withLock {
            let request = try pendingRequest(id: requestId)
            do {
                let instant = now()
                guard try store.deny(requestId: requestId, at: instant) else {
                    // The store saw another state than the one read above.
                    _ = try pendingRequest(id: requestId)
                    throw DomainError.failed("The denial could not be stored.")
                }
                return request.with(state: .denied, decidedAt: instant)
            } catch let refusal as DomainError {
                throw refusal
            } catch {
                throw DomainError.failed("The denial could not be stored.")
            }
        }
    }

    /// The request a decision is about, as it stands now: an expired request is
    /// already decided, and one past retention names nothing. Called inside the
    /// boundary, where no other decision can intervene before the commit.
    private func pendingRequest(id: String) throws -> GrantRequestRecord {
        let request: GrantRequestRecord?
        do { request = try store.request(id: id) } catch {
            throw DomainError.failed("The grant store is unavailable.")
        }
        guard let request = request.flatMap(standing) else {
            throw DomainError.unavailable("No request has this ID.")
        }
        guard request.state == .pending else { throw DomainError.alreadyDecided(request.state) }
        return request
    }

    /// Whether the engine executes anything for this principal. An anonymous
    /// principal is admitted here and held to its one operation by the engine.
    func admits(_ principal: Principal) throws -> Bool {
        try boundary.withLock { try currentlyAdmits(principal) }
    }

    /// Called inside the boundary.
    private func currentlyAdmits(_ principal: Principal) throws -> Bool {
        switch principal {
        case .anonymous: return true
        // The stored state: expiry and retention change what the requester
        // reads, never whether its secret is status-only.
        case .requester(let id): return try store.request(id: id)?.state.isStatusOnly == true
        case .grant, .localConsole: return try currentCapabilities(of: principal) != nil
        }
    }

    /// The capabilities the principal holds now, or nil when it is not admitted.
    /// A store failure throws: the caller refuses, it never assumes authority.
    func capabilities(of principal: Principal) throws -> Set<String>? {
        try boundary.withLock { try currentCapabilities(of: principal) }
    }

    private func currentCapabilities(of principal: Principal) throws -> Set<String>? {
        switch principal {
        case .grant(let id):
            guard let grant = try store.grant(id: id), grant.state == .active else { return nil }
            return Set(grant.capabilities)
        case .localConsole:
            return [CoreCapability.manage]
        case .requester, .anonymous:
            // Not an empty set: `.admitted` must refuse them too.
            return nil
        }
    }

    /// Every requirement of one field against the authority the principal holds
    /// at a single reading of it, so a revocation that lands between two members
    /// cannot make the first unmet member a later one than it was.
    func check(_ requirements: [FieldAuthority], for principal: Principal) throws {
        _ = try admit(requirements, for: principal)
    }

    func check(_ requirement: FieldAuthority, for principal: Principal) throws {
        try check([requirement], for: principal)
    }

    /// `check`, which also returns the grant scope of the admitted principal: the
    /// scope of its grant, drawn at the first admission of that grant in this
    /// run, or an empty scope for a principal without a grant. The whole check
    /// and the draw are one critical section of the boundary, so no revocation
    /// commits between them.
    func admit(_ requirements: [FieldAuthority], for principal: Principal) throws -> String {
        try boundary.withLock {
            let held: Set<String>?
            do { held = try currentCapabilities(of: principal) } catch {
                throw DomainError.failed("The grant store is unavailable.")
            }
            for requirement in requirements {
                try check(requirement, held: held, for: principal)
            }
            guard case .grant(let id) = principal else { return "" }
            if let scope = scopes[id] { return scope }
            let scope = Self.drawScope()
            scopes[id] = scope
            return scope
        }
    }

    /// 32 random lowercase hexadecimal digits from the system generator. The
    /// scope derives from nothing about the grant, so it names no grant across
    /// runs and confers no authority.
    private static func drawScope() -> String {
        var generator = SystemRandomNumberGenerator()
        return (0..<2).map { _ in
            let text = String(generator.next() as UInt64, radix: 16)
            return String(repeating: "0", count: 16 - text.count) + text
        }.joined()
    }

    /// Called inside the boundary.
    private func check(
        _ requirement: FieldAuthority, held: Set<String>?, for principal: Principal
    ) throws {
        switch requirement {
        case .anonymousEnrollment:
            guard case .anonymous = principal else { throw DomainError.enrollmentIsAnonymous }
        case .requestStatus:
            if case .requester = principal {
                let statusOnly: Bool
                do { statusOnly = try currentlyAdmits(principal) } catch {
                    throw DomainError.failed("The grant store is unavailable.")
                }
                guard statusOnly else { throw DomainError.capabilityDenied(nil) }
            } else {
                guard held != nil else { throw DomainError.capabilityDenied(nil) }
            }
        case .admitted:
            guard held != nil else { throw DomainError.capabilityDenied(nil) }
        case .capability(let name):
            guard let held, held.contains(name) else { throw DomainError.capabilityDenied(name) }
        }
    }

    /// Resolves a presented bearer credential to its active grant, or to the
    /// status-only principal of the unapproved request it was submitted with.
    /// Every stored digest is compared, in constant time and without an early
    /// exit. A grant with this digest decides alone, whatever its state: a
    /// revoked grant's secret is nothing, never a requester again.
    func authenticate(bearer: String) throws -> Principal? {
        guard let digest = Credential.digest(ofPresented: bearer) else { return nil }
        let (grants, requests) = try boundary.withLock { (try store.grants(), try store.requests()) }
        var grant: GrantRecord?
        for candidate in grants
        where Credential.constantTimeEqual(candidate.credentialDigest, digest) {
            grant = candidate
        }
        var request: GrantRequestRecord?
        for candidate in requests
        where Credential.constantTimeEqual(candidate.credentialDigest, digest) {
            request = candidate
        }
        if let grant { return grant.state == .active ? .grant(id: grant.id) : nil }
        guard let request, request.state.isStatusOnly else { return nil }
        return .requester(requestId: request.id)
    }
}
