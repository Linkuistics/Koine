import Foundation
import KoineProviderAPI
import Testing

@testable import KoineCore
@testable import KoineProviderLoader
@testable import KoineServer

/// Framework minor 2 and `grant-bound-lifetimes-v1` (docs/specs/machine.md, "Grant-bound lifetimes"), over the
/// compiled fixture variant `grant-bound` (G). The fixture serves the scope of each request and each scope of a grant
/// end as fields, and it appends each lifecycle call of the host to a file that a test names. So a test sees what the
/// compiled provider received, over loopback HTTP, and it sees an orderly stop after the host is gone.
@Suite struct GrantBoundLifetimeTests {
    static let scope = "{ fixtureGlGrantScope }"
    static let ended = "{ fixtureGlEndedScopes }"
    static let record = "mutation($path: String!) { fixtureGlRecordLifecycle(path: $path) }"
    static let revoke = "mutation($id: ID!) { koineRevokeGrant(grantId: $id) { state } }"
    static let ownGrant = "{ koine { ownGrant { grantId } } }"

    static func root() throws -> URL { try ProviderLoaderTests.variantRoot("grant-bound") }

    /// A client of the harness: its credential and its grant identifier.
    struct Client {
        let credential: String
        let grantId: String
        var authorization: String { "Bearer \(credential)" }
    }

    static func client(_ harness: Harness, _ label: String, _ capabilities: [String]) async throws -> Client {
        let credential = try await harness.consoleGrant(label: label, capabilities: capabilities)
        let reply = try await harness.post(ownGrant, authorization: "Bearer \(credential)")
        let grant = (reply.data?["koine"] as? [String: Any])?["ownGrant"] as? [String: Any]
        return Client(credential: credential, grantId: try #require(grant?["grantId"] as? String))
    }

    static func scope(_ harness: Harness, _ client: Client) async throws -> String {
        let reply = try await harness.post(scope, authorization: client.authorization)
        #expect(reply.errors.isEmpty, "\(reply.errors)")
        return try #require(reply.data?["fixtureGlGrantScope"] as? String)
    }

    static func lines(_ log: URL) -> [String] {
        ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    // MARK: The scope

    /// Each grant has one scope in a run: 32 random lowercase hexadecimal digits that neither are nor contain the
    /// identifier or the credential of the grant. Another grant has another scope, and the same grant has another
    /// scope in the next run.
    @Test func eachGrantHasOneRandomScopeForEachRunThatIsNoGrantIdentifier() async throws {
        let harness = try await Harness(providerRoots: [try Self.root()])
        let first = try await Self.client(harness, "first", ["fixturegl:read"])
        let second = try await Self.client(harness, "second", ["fixturegl:read"])

        let scope = try await Self.scope(harness, first)
        #expect(try await Self.scope(harness, first) == scope, "one scope for each grant in a run")
        #expect(scope.utf8.count == 32 && InteractionScopeShape.isHex(scope), "\(scope)")
        let grantText = first.grantId.replacingOccurrences(of: "-", with: "")
        for identity in [first.grantId, grantText, first.credential] {
            #expect(!scope.contains(identity) && !identity.contains(scope), "the scope names no grant")
        }
        #expect(try await Self.scope(harness, second) != scope, "another grant has another scope")

        try await harness.restart()
        let next = try await Self.scope(harness, first)
        #expect(next != scope, "the next run draws a new scope")
        #expect(next.utf8.count == 32)
        await harness.stop()
    }

    /// A principal without a grant has an empty scope. The local console is admitted without a grant.
    @Test func aPrincipalWithoutAGrantHasAnEmptyScope() throws {
        let authority = Authority(store: ScriptedStore(), policy: .version1, now: { Date() })
        #expect(try authority.admit([.capability(CoreCapability.manage)], for: .localConsole) == "")
        #expect(try authority.admit([.anonymousEnrollment], for: .anonymous) == "")
    }

    /// A refused check draws no scope: a revocation of a grant whose every check was refused has no scope to return.
    @Test func aRefusedCheckDrawsNoScope() throws {
        let store = ScriptedStore()
        let grant = GrantRecord(
            id: "refused", clientLabel: "refused", capabilities: [], credentialDigest: "digest", state: .active
        )
        try store.insert(grant)
        let authority = Authority(store: store, policy: .version1, now: { Date() })
        #expect(throws: DomainError.self) {
            try authority.admit([.capability("fixturegl:read")], for: .grant(id: "refused"))
        }
        #expect(try authority.revoke(grantId: "refused").scope == nil)
    }

    // MARK: The notice

    /// The host commits the revocation, and then it calls `grantEnded(_:)` on the provider once, with the scope of
    /// that grant. A repeated revocation and a revocation of a grant with no admission in the run call nothing. An
    /// orderly stop reaches the provider after the notice.
    @Test func aRevocationAndAnOrderlyStopReachTheProvider() async throws {
        let harness = try await Harness(providerRoots: [try Self.root()])
        let manager = try await Self.client(harness, "manager", ["koine:manage"])
        let revoked = try await Self.client(harness, "revoked", ["fixturegl:read", "fixturegl:control"])
        let kept = try await Self.client(harness, "kept", ["fixturegl:read"])
        // Its one request is the read of its own grant, which admits it in the run. So it stands for a grant that
        // the provider never saw: the notice names its scope, and the provider holds nothing of it.
        let idle = try await Self.client(harness, "idle", ["fixturegl:read"])

        let log = FileManager.default.temporaryDirectory
            .appendingPathComponent("koine-grant-bound-\(UUID().uuidString).log")
        defer { try? FileManager.default.removeItem(at: log) }
        let recording = try await harness.post(
            Self.record, variables: ["path": log.path], authorization: revoked.authorization)
        #expect(recording.data?["fixtureGlRecordLifecycle"] as? Bool == true, "\(recording.errors)")
        let revokedScope = try await Self.scope(harness, revoked)
        let keptScope = try await Self.scope(harness, kept)

        let revocation = try await harness.post(
            Self.revoke, variables: ["id": revoked.grantId], authorization: manager.authorization)
        #expect(revocation.errors.isEmpty, "\(revocation.errors)")
        // The notice is part of the revocation, so it is in the file when the response arrives.
        #expect(Self.lines(log) == ["grantEnded \(revokedScope)"])

        // An idempotent repeat calls nothing.
        _ = try await harness.post(Self.revoke, variables: ["id": revoked.grantId], authorization: manager.authorization)
        #expect(Self.lines(log) == ["grantEnded \(revokedScope)"])
        // A grant that a check admitted has a scope, whether or not the provider saw it, and its revocation names it.
        let idleRevocation = try await harness.post(
            Self.revoke, variables: ["id": idle.grantId], authorization: manager.authorization)
        #expect(idleRevocation.errors.isEmpty, "\(idleRevocation.errors)")
        let lines = Self.lines(log)
        #expect(lines.count == 2 && lines[0] == "grantEnded \(revokedScope)" && lines[1].hasPrefix("grantEnded "))
        #expect(lines.last != "grantEnded \(keptScope)")

        let ended = try await harness.post(Self.ended, authorization: kept.authorization)
        let scopes = ended.data?["fixtureGlEndedScopes"] as? [String] ?? []
        #expect(scopes.count == 2 && scopes.first == revokedScope, "\(scopes)")
        #expect(!scopes.contains(keptScope))

        // The revoked grant makes no later call.
        let after = try await harness.post(Self.scope, authorization: revoked.authorization)
        #expect(after.status == 401)

        await harness.stop()
        #expect(Self.lines(log).last == "stop")
        #expect(Self.lines(log).count == 3)
    }

    // MARK: Before load

    /// A host of framework minor 1 refuses the provider before load, because the provider needs minor 2. A host of
    /// minor 2 that lacks the feature refuses it for the feature. The control is the host as it is, which loads it.
    @Test func aHostWithoutMinor2OrWithoutTheFeatureRefusesTheProviderBeforeLoad() async throws {
        let root = try Self.root()
        func select(_ host: HostCompatibility) async throws -> (ProviderSelectionResult, ProviderSelectionTests.Recorder) {
            let recorder = ProviderSelectionTests.Recorder()
            var seam = ProviderLoader.Seam()
            seam.load = { try recorder.load($0) }
            seam.assessment = { recorder.assess($0) }
            let sealed = seam
            let result = try await withCheckedThrowingContinuation { continuation in
                Harness.constructing.async {
                    continuation.resume(
                        with: Result {
                            try ProviderLoader.selectAndLoad(
                                roots: [.installed(root)], catalogue: .success(Harness.reservedDesktop),
                                staging: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
                                host: host, seam: sealed)
                        })
                }
            }
            return (result, recorder)
        }
        let cases: [(HostCompatibility, String)] = [
            (
                HostCompatibility(frameworkMajor: 1, frameworkMinor: 1, features: koineHostFeatures),
                "requires provider framework 1.2 or later; this Koine supplies 1.1"
            ),
            (
                HostCompatibility(features: koineHostFeatures.subtracting(["grant-bound-lifetimes-v1"])),
                "grant-bound-lifetimes-v1"
            ),
        ]
        for (host, reason) in cases {
            let (result, recorder) = try await select(host)
            let report = try #require(result.reports.first { $0.provider == "fixturegl" })
            guard case .incompatible(let stated) = report.outcome else {
                Issue.record("not refused as incompatible: \(report.outcome)")
                continue
            }
            #expect(stated.contains(reason), Comment(rawValue: stated))
            #expect(recorder.attempts.isEmpty, "it was never loaded")
        }
        // The control passes the minor and the feature. Then the seam loads it, or, when another test of this process
        // already loaded the same image, the principal-class check refuses it. That check comes after compatibility.
        let (control, recorder) = try await select(HostCompatibility(features: koineHostFeatures))
        let accepted = try #require(control.reports.first { $0.provider == "fixturegl" })
        if case .incompatible = accepted.outcome { Issue.record("refused by the host as it is") }
        let collided = accepted.reason == "principal-collision"
        #expect(recorder.attempts.map(\.providerId) == (collided ? [] : ["fixturegl"]), "\(control.reports)")
    }

    /// The host states the framework minor and the feature, and the loader maps the feature to that minor.
    @Test func theHostAdvertisesMinor2AndTheFeature() {
        #expect(HostCompatibility.frameworkMinor == 2)
        #expect(koineHostFeatures.contains(ProviderDescriptor.grantBoundLifetimesFeature))
        #expect(ProviderDescriptor.grantBoundLifetimesFeature == "grant-bound-lifetimes-v1")
        #expect(ProviderLoader.featureMinimumMinors["grant-bound-lifetimes-v1"] == 2)
    }
}

/// The shape of a scope, for the tests.
enum InteractionScopeShape {
    static func isHex(_ text: String) -> Bool {
        text.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
}
