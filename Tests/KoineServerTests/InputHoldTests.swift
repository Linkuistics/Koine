import AppKit
import ApplicationServices
import Foundation
import KoineCore
import Testing

@testable import KoineProviderLoader

@testable import KoineServer

/// The five hold operations of input 1.1.0 on the real signed bundle (G), asked over loopback HTTP
/// (docs/specs/app-input.md, "Holds").
///
/// **No hold reaches an app of this host.** A test calls a hold operation only where Koine refuses before it posts:
/// without the capability, with a denied or revoked grant, with an empty list of held modifiers, for the Koine process,
/// for a stale target, for a process that is not an app, for a malformed hold reference, and for a hold reference of
/// an earlier run. The last two resolve before the consent, so they hold on a host without consent too. The walks
/// themselves are the VM acceptance (`held-interactions-acceptance-k6`).
@Suite struct InputHoldTests {
    static let start = """
        mutation($target: Reference!, $modifiers: [InputModifier!]!) {
          inputStartHold(target: $target, modifiers: $modifiers, opening: { key: TAB, modifiers: [] },
            cancel: { key: ESCAPE, modifiers: [] }, route: PROCESS) { outcome hold end { reason cleanup } } }
        """

    /// The four calls on a hold, each as its field name and its operation text.
    static let calls: [(field: String, operation: String)] = [
        ("inputStepHold", "mutation($hold: Reference!) { inputStepHold(hold: $hold, chord: { key: TAB, modifiers: [SHIFT] }) { outcome hold end { reason cleanup } } }"),
        ("inputRenewHold", "mutation($hold: Reference!) { inputRenewHold(hold: $hold) { outcome hold end { reason cleanup } } }"),
        ("inputConfirmHold", "mutation($hold: Reference!) { inputConfirmHold(hold: $hold) { outcome hold end { reason cleanup } } }"),
        ("inputCancelHold", "mutation($hold: Reference!) { inputCancelHold(hold: $hold) { outcome hold end { reason cleanup } } }"),
    ]

    /// A hold reference of another run. This run draws its own random identifier, so it never draws this one.
    static let earlier = "koine://input/hold/00000000000000000000000000000000/1"

    static func koineTarget() throws -> String {
        InputProviderTests.reference(getpid(), start: try InputProviderTests.startMicroseconds(getpid()))
    }

    /// The reply of a Start that Koine refused before it posted. Without consent, that is `os-permission`. With
    /// consent, it is `expected`.
    static func expectRefused(
        _ reply: Harness.Reply, _ expected: InputProviderTests.Refusal, sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        guard InputProviderTests.consented else {
            #expect(reply.data?["inputStartHold"] is NSNull, sourceLocation: sourceLocation)
            let extensions = try InputProviderTests.extensions(reply)
            #expect(extensions["permissionClass"] as? String == "os-permission", sourceLocation: sourceLocation)
            #expect(extensions["osPermission"] as? String == "accessibility", sourceLocation: sourceLocation)
            return
        }
        switch expected {
        case .unavailable:
            #expect(reply.data?["inputStartHold"] is NSNull, sourceLocation: sourceLocation)
            #expect(
                try InputProviderTests.extensions(reply)["kind"] as? String == "unavailable",
                sourceLocation: sourceLocation)
        case .protectedTarget:
            #expect(reply.errors.isEmpty, sourceLocation: sourceLocation)
            let receipt = reply.data?["inputStartHold"] as? [String: Any]
            #expect(receipt?["outcome"] as? String == "PROTECTED_TARGET", sourceLocation: sourceLocation)
            #expect(receipt?["hold"] is NSNull, sourceLocation: sourceLocation)
            #expect(receipt?["end"] is NSNull, sourceLocation: sourceLocation)
        }
    }

    // MARK: The release and its host feature

    /// The bundle is release 1.1.0 with schema 1.1.0. It needs framework minor 2, and it requires
    /// grant-bound-lifetimes-v1 and input-disclosures-v1, which the core advertises beside its other features.
    @Test func theHostAdvertisesTheFeatureThatTheBundleRequires() throws {
        #expect(koineHostFeatures.contains("input-disclosures-v1"))
        #expect(inputDisclosuresFeature == "input-disclosures-v1")
        let manifest = try #require(
            JSONSerialization.jsonObject(
                with: Data(
                    contentsOf: try DesktopProviderTests.root().appendingPathComponent("Input.koineprovider/manifest.json"))
            ) as? [String: Any])
        #expect(
            manifest["requiredFeatures"] as? [String]
                == ["additional-capabilities-v1", "grant-bound-lifetimes-v1", "input-disclosures-v1"])
        #expect((manifest["framework"] as? [String: Any])?["minimumMinor"] as? Int == 2)
        #expect(koineHostFeatures.contains("grant-bound-lifetimes-v1"))
        #expect(manifest["version"] as? String == "1.1.0" && manifest["schemaVersion"] as? String == "1.1.0")
    }

    /// A host that does not advertise input-disclosures-v1, as the released 0.8.0 host does not, refuses the real
    /// input bundle before it loads, and the row names the missing feature.
    @Test func aHostWithoutTheFeatureRefusesTheInputBundleBeforeItLoads() async throws {
        let recorder = ProviderSelectionTests.Recorder()
        var seam = ProviderLoader.Seam()
        let team = try DesktopProviderTests.team()
        seam.hostTeam = { team }
        seam.load = { try recorder.load($0) }
        seam.assessment = { recorder.assess($0) }
        let root = try DesktopProviderTests.root()
        let catalogue = try DesktopProviderTests.catalogue()
        let sealed = seam
        func select(_ host: HostCompatibility) async throws -> ProviderSelectionResult {
            try await withCheckedThrowingContinuation { continuation in
                Harness.constructing.async {
                    continuation.resume(
                        with: Result {
                            try ProviderLoader.selectAndLoad(
                                roots: [.bundled(root)], catalogue: .success(catalogue),
                                staging: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
                                host: host, seam: sealed)
                        })
                }
            }
        }
        let result = try await select(HostCompatibility(features: koineHostFeatures.subtracting(["input-disclosures-v1"])))
        let input = try #require(result.reports.first { $0.provider == "input" })
        guard case .incompatible(let reason) = input.outcome else {
            Issue.record("the input bundle was not refused as incompatible: \(input.outcome)")
            return
        }
        #expect(reason.contains("input-disclosures-v1"), Comment(rawValue: reason))
        #expect(!recorder.attempts.map(\.providerId).contains("input"), "it was never loaded")

        // A host of framework minor 1, as the released 0.8.0 host is, refuses it for the minor. A host of minor 2
        // without grant-bound-lifetimes-v1 refuses it for that feature.
        let minor1 = try await select(HostCompatibility(frameworkMajor: 1, frameworkMinor: 1, features: koineHostFeatures))
        let old = try #require(minor1.reports.first { $0.provider == "input" })
        guard case .incompatible(let minorReason) = old.outcome else {
            Issue.record("the input bundle was not refused by a minor-1 host: \(old.outcome)")
            return
        }
        #expect(minorReason.contains("1.2 or later"), Comment(rawValue: minorReason))
        let unbound = try await select(
            HostCompatibility(features: koineHostFeatures.subtracting(["grant-bound-lifetimes-v1"])))
        let refused = try #require(unbound.reports.first { $0.provider == "input" })
        guard case .incompatible(let featureReason) = refused.outcome else {
            Issue.record("the input bundle was not refused without the feature: \(refused.outcome)")
            return
        }
        #expect(featureReason.contains("grant-bound-lifetimes-v1"), Comment(rawValue: featureReason))
        #expect(!recorder.attempts.map(\.providerId).contains("input"), "it was never loaded")

        // The control: the same bundle on a host that advertises the feature is not refused for it.
        let control = try await select(HostCompatibility(features: koineHostFeatures))
        let accepted = try #require(control.reports.first { $0.provider == "input" })
        if case .incompatible = accepted.outcome { Issue.record("refused though the host advertises the feature") }
    }

    // MARK: The served contribution

    /// The descriptions state the capability, the two routes, the bound, the ends and the recovery. The receipt types
    /// serve the designed fields and values.
    @Test func theDescriptionsStateTheRoutesTheEndsAndTheRecovery() async throws {
        let harness = try await DesktopProviderTests.harness()
        let anyone = try await harness.consoleGrant(label: "anyone", capabilities: [])
        func type(_ name: String) -> String { "\(name.prefix(1).lowercased())\(name.dropFirst()): __type(name: \"\(name)\") { description fields { name } inputFields { name } enumValues { name } }" }
        let names = ["InputHoldReceipt", "InputHoldEnd", "InputHoldOutcome", "InputHoldEndReason", "InputHoldCleanup", "InputHoldRoute", "InputChord"]
        let reply = try await harness.post(
            "{ m: __type(name: \"Mutation\") { fields { name description } } \(names.map(type).joined(separator: " ")) }",
            authorization: "Bearer \(anyone)")
        #expect(reply.errors.isEmpty, "\(reply.json)")
        let mutations = (reply.data?["m"] as? [String: Any])?["fields"] as? [[String: Any]] ?? []
        func description(_ name: String) -> String {
            mutations.first { $0["name"] as? String == name }?["description"] as? String ?? ""
        }
        let start = description("inputStartHold")
        #expect(start.hasPrefix("input:control. Starts a hold on this target."))
        for phrase in [
            "On the PROCESS route, the press and the release of each held modifier go there too",
            "On the SESSION route, Koine posts the press and the release of each held modifier at the HID event tap",
            "A SESSION hold needs the target in front.", "Koine never brings the target to the front.",
            "Koine keeps at most one open hold.", "when 10 seconds pass with no call on the hold",
            "press Escape in the target app, and then press and release each held modifier.",
        ] {
            #expect(start.contains(phrase), "\(phrase)")
        }
        for name in ["inputStepHold", "inputRenewHold", "inputConfirmHold", "inputCancelHold"] {
            let text = description(name)
            #expect(text.hasPrefix("input:control. "), "\(name)")
            #expect(text.contains("reports ENDED"), "\(name)")
        }
        #expect(description("inputRenewHold").contains("Renews the 10-second bound of this open hold, and sends nothing."))
        func values(_ key: String, _ field: String = "enumValues") -> [String] {
            ((reply.data?[key] as? [String: Any])?[field] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        }
        #expect(Set(values("inputHoldReceipt", "fields")) == ["outcome", "hold", "end"], "introspection sorts fields by name")
        #expect(Set(values("inputHoldEnd", "fields")) == ["reason", "cleanup"])
        #expect(Set(values("inputChord", "inputFields")) == ["key", "modifiers"])
        #expect(
            values("inputHoldOutcome")
                == ["STARTED", "STEPPED", "RENEWED", "CONFIRMED", "CANCELLED", "ENDED", "PROTECTED_TARGET", "HOLD_OPEN", "TARGET_NOT_FRONT"])
        #expect(
            values("inputHoldEndReason")
                == ["CONFIRMED", "CANCELLED", "FRONT_APP_CHANGED", "INACTIVE", "GRANT_REVOKED", "TARGET_ENDED", "KOINE_STOPPED"])
        #expect(values("inputHoldCleanup") == ["SENT", "UNCONFIRMED"])
        #expect(values("inputHoldRoute") == ["PROCESS", "SESSION"])
        let receipt = (reply.data?["inputHoldReceipt"] as? [String: Any])?["description"] as? String
        #expect(receipt?.hasPrefix("Control-authorized output. It says what Koine did with the hold.") == true)
        await harness.stop()
    }

    /// Management serves the input:control text of Koine 0.9.0. It states the reach of a hold, its ends and the
    /// recovery, and it says that an earlier grant gets this reach.
    @Test func managementServesTheDisclosureOfAHold() async throws {
        let harness = try await DesktopProviderTests.harness()
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let reply = try await harness.post(
            "{ koineManagement { capabilityDisclosures { capability disclosure } } }", authorization: "Bearer \(manager)")
        #expect(reply.errors.isEmpty)
        let entries = try #require(
            (reply.data?["koineManagement"] as? [String: Any])?["capabilityDisclosures"] as? [[String: String]])
        let served = try #require(entries.first { $0["capability"] == "input:control" }?["disclosure"])
        #expect(served == CapabilityDisclosures.inputControl)
        for phrase in [
            "It can also hold modifier keys down in a chosen app across several steps, as for a list of recent tabs.",
            "A hold can reach the whole session.",
            "Koine ends a hold when another app comes to the front, or after 10 seconds with no call from the client.",
            "It also ends a hold when this grant is revoked, and when Koine quits.",
            "If Koine crashes during a hold, press Escape in that app, and then press and release each held key.",
            "A grant from an earlier Koine version that holds input:control gets this reach too.",
        ] {
            #expect(served.contains(phrase), "\(phrase)")
        }
        await harness.stop()
    }

    // MARK: Authority

    /// Read-only, desktop-only and empty grants cannot start or drive a hold: Koine refuses before it asks the
    /// provider, so the test posts nothing.
    @Test(arguments: [["input:read"], ["desktop:read", "desktop:control"], [String]()])
    func aHoldWithoutInputControlIsRefusedBeforeTheProviderIsAsked(capabilities: [String]) async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: capabilities)
        var replies = [
            ("inputStartHold", try await harness.post(
                Self.start, variables: ["target": try Self.koineTarget(), "modifiers": ["CONTROL"]],
                authorization: "Bearer \(client)"))
        ]
        for call in Self.calls {
            replies.append(
                (call.field, try await harness.post(
                    call.operation, variables: ["hold": Self.earlier], authorization: "Bearer \(client)")))
        }
        for (field, reply) in replies {
            #expect(reply.data?[field] == nil || reply.data?[field] is NSNull, "\(field)")
            let extensions = try InputProviderTests.extensions(reply)
            #expect(extensions["permissionClass"] as? String == "capability", "\(field)")
            #expect(extensions["requiredCapability"] as? String == "input:control", "\(field)")
        }
        await harness.stop()
    }

    /// A denied request gives no grant, and a revoked grant authenticates no longer. Neither starts a hold.
    @Test func aDeniedOrRevokedGrantCannotStartAHold() async throws {
        let harness = try await DesktopProviderTests.harness()
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let variables: [String: Any] = ["target": try Self.koineTarget(), "modifiers": ["CONTROL"]]

        let secret = Credential.generate()
        let receipt = try await GrantEnrollmentTests().enrol(harness, secret, capabilities: ["input:control"])
        let denial = try await harness.post(
            GrantDecisionTests.deny, variables: ["id": receipt.id], authorization: "Bearer \(manager)")
        #expect(denial.errors.isEmpty)
        let denied = try await harness.post(Self.start, variables: variables, authorization: "Bearer \(secret.encoded)")
        #expect(denied.status == 403)
        #expect(denied.data?["inputStartHold"] == nil)

        let created = try await harness.post(
            Harness.createGrant, variables: ["label": "client", "capabilities": ["input:control"]],
            authorization: "Bearer \(manager)")
        let grant = try #require(created.data?["koineCreateGrant"] as? [String: Any])
        let credential = try #require(grant["credential"] as? String)
        let id = try #require((grant["grant"] as? [String: Any])?["grantId"] as? String)
        let revoked = try await harness.post(
            "mutation($id: ID!) { koineRevokeGrant(grantId: $id) { grantId } }", variables: ["id": id],
            authorization: "Bearer \(manager)")
        #expect(revoked.errors.isEmpty)
        let reply = try await harness.post(Self.start, variables: variables, authorization: "Bearer \(credential)")
        #expect(reply.status == 401)
        await harness.stop()
    }

    // MARK: Refusals before a post (G safety)

    /// A hold reference of an earlier run reports ENDED with KOINE_STOPPED and UNCONFIRMED on each call. The call
    /// resolves the reference before it reads the consent, so this holds on a host without consent too, and Koine
    /// posts nothing.
    @Test func aReferenceOfAnEarlierRunReportsKoineStoppedWithoutConsent() async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: ["input:control"])
        for call in Self.calls {
            let reply = try await harness.post(
                call.operation, variables: ["hold": Self.earlier], authorization: "Bearer \(client)")
            #expect(reply.errors.isEmpty, "\(call.field): \(reply.json)")
            let receipt = try #require(reply.data?[call.field] as? [String: Any], "\(call.field)")
            #expect(receipt["outcome"] as? String == "ENDED", "\(call.field)")
            #expect(receipt["hold"] as? String == Self.earlier, "\(call.field)")
            let end = receipt["end"] as? [String: Any]
            #expect(end?["reason"] as? String == "KOINE_STOPPED", "\(call.field)")
            #expect(end?["cleanup"] as? String == "UNCONFIRMED", "\(call.field)")
        }
        await harness.stop()
    }

    /// A reference that names no hold is unavailable on any host, because the call resolves it first.
    @Test func aReferenceThatNamesNoHoldIsUnavailable() async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: ["input:control"])
        for hold in [try Self.koineTarget(), "koine://input/hold/0000/1"] {
            for call in Self.calls {
                let reply = try await harness.post(
                    call.operation, variables: ["hold": hold], authorization: "Bearer \(client)")
                #expect(reply.data?[call.field] is NSNull, "\(call.field) \(hold)")
                #expect(try InputProviderTests.extensions(reply)["kind"] as? String == "unavailable", "\(call.field) \(hold)")
            }
        }
        await harness.stop()
    }

    /// An empty list of held modifiers is an invalid argument, an error with no kind. Koine decides it before the
    /// consent checks, so it holds on any host and attempts nothing.
    @Test func anEmptyListOfHeldModifiersIsAnInvalidArgument() async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: ["input:control"])
        let reply = try await harness.post(
            Self.start, variables: ["target": try Self.koineTarget(), "modifiers": [String]()],
            authorization: "Bearer \(client)")
        #expect(reply.data?["inputStartHold"] is NSNull)
        let error = try #require(reply.errors.first)
        #expect(error["path"] as? [String] == ["inputStartHold"])
        #expect((error["extensions"] as? [String: Any])?["kind"] == nil)
        await harness.stop()
    }

    /// The Koine process is the protected target of a Start. Here it is this test process.
    @Test func theKoineProcessIsRefusedWithProtectedTarget() async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: ["input:control"])
        let reply = try await harness.post(
            Self.start, variables: ["target": try Self.koineTarget(), "modifiers": ["CONTROL"]],
            authorization: "Bearer \(client)")
        try Self.expectRefused(reply, .protectedTarget)
        await harness.stop()
    }

    /// A stale target and a process that is not an app are unavailable at a Start.
    @Test func aStaleTargetOrAProcessThatIsNotAnAppIsUnavailable() async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: ["input:control"])
        let child = try InputProviderTests.child()
        defer { child.terminate() }
        let stale = InputProviderTests.reference(getpid(), start: try InputProviderTests.startMicroseconds(getpid()) + 1)
        let pid = child.processIdentifier
        let notAnApp = InputProviderTests.reference(pid, start: try InputProviderTests.startMicroseconds(pid))
        for target in [stale, notAnApp] {
            let reply = try await harness.post(
                Self.start, variables: ["target": target, "modifiers": ["CONTROL"]], authorization: "Bearer \(client)")
            try Self.expectRefused(reply, .unavailable)
        }
        await harness.stop()
    }
}
