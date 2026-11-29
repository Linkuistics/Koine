import Foundation
import KoineCore
import KoineSQLiteStore
import KoineServer
import Testing

/// Grant listing and revocation over loopback HTTP. The console only mints the
/// first `koine:manage` grant; everything after is an ordinary client.
@Suite struct GrantManagementTests {
    static let grants = "{ koineManagement { grants { grantId clientLabel capabilities state } } }"

    static let revoke = """
        mutation Revoke($id: ID!) { koineRevokeGrant(grantId: $id) { grantId clientLabel state } }
        """

    /// A harness with one manager grant, and the manager's own grant ID.
    private func managed() async throws -> (Harness, manager: String, managerId: String) {
        let harness = try await Harness()
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let reply = try await harness.post(Harness.koine, authorization: "Bearer \(manager)")
        let koine = try #require(reply.data?["koine"] as? [String: Any])
        let own = try #require(koine["ownGrant"] as? [String: Any])
        return (harness, manager, try #require(own["grantId"] as? String))
    }

    private func create(
        _ harness: Harness, as bearer: String, label: String, capabilities: [String] = []
    ) async throws -> (id: String, credential: String) {
        let reply = try await harness.post(
            Harness.createGrant, variables: ["label": label, "capabilities": capabilities],
            authorization: "Bearer \(bearer)"
        )
        let created = try #require(reply.data?["koineCreateGrant"] as? [String: Any])
        let grant = try #require(created["grant"] as? [String: Any])
        return (try #require(grant["grantId"] as? String), try #require(created["credential"] as? String))
    }

    private func listed(_ harness: Harness, as bearer: String) async throws -> [[String: Any]] {
        let reply = try await harness.post(Self.grants, authorization: "Bearer \(bearer)")
        let management = try #require(reply.data?["koineManagement"] as? [String: Any])
        return try #require(management["grants"] as? [[String: Any]])
    }

    // MARK: Capability disclosures

    static let disclosures =
        "{ koineManagement { capabilityDisclosures { capability disclosure } } }"

    @Test func aManagerReadsTheDesktopInputMenusAndWorkspaceDisclosures() async throws {
        let (harness, manager, _) = try await managed()
        let reply = try await harness.post(Self.disclosures, authorization: "Bearer \(manager)")
        #expect(reply.errors.isEmpty)
        let management = try #require(reply.data?["koineManagement"] as? [String: Any])
        let entries = try #require(management["capabilityDisclosures"] as? [[String: String]])
        #expect(
            entries.map { $0["capability"] } == [
                "desktop:control", "desktop:read", "input:control", "input:read", "menus:control", "menus:read",
                "workspace:control", "workspace:read",
            ])
        // Window layout and then pointer and media widen both desktop capabilities, and an earlier grant gets the
        // wider reach.
        let desktopControl = try #require(entries.first { $0["capability"] == "desktop:control" }?["disclosure"])
        #expect(desktopControl == CapabilityDisclosures.desktopControl)
        #expect(desktopControl.contains("Moves and resizes any window of an application with a Dock icon"))
        #expect(desktopControl.contains("moves the pointer to the centre of the display"))
        #expect(desktopControl.contains("Nudges the pointer one point to the right and back"))
        #expect(desktopControl.contains("macOS sends them to the Now Playing app in Control Center"))
        #expect(desktopControl.contains("play/pause can make macOS open Music and bring it to the front"))
        #expect(desktopControl.contains("which change the output volume of this Mac or mute it"))
        #expect(desktopControl.contains("It never clicks, and it never types into an app."))
        #expect(desktopControl.contains("turns off the enhanced accessibility setting"))
        #expect(desktopControl.contains("A grant from an earlier Koine version that holds desktop:control gets this reach too."))
        // The app menu bar adds the press of the Apple menu, which needs menus:control in the same grant.
        #expect(desktopControl.hasSuffix(
            "With menus:control in the same grant, it presses the items of the Apple menu, such as About This Mac, "
                + "Sleep, Restart, Shut Down, Lock Screen and Log Out. Restart, Shut Down and Log Out each have an "
                + "item that acts at once, without asking."))
        let desktopRead = try #require(entries.first { $0["capability"] == "desktop:read" }?["disclosure"])
        #expect(desktopRead.contains("Lists the windows of every application with a Dock icon on the current Space."))
        #expect(desktopRead == CapabilityDisclosures.desktopRead)
        #expect(desktopRead.contains("A title can contain a document name, a web page title or a message subject."))
        #expect(desktopRead.contains("and it reads the position of the pointer."))
        #expect(desktopRead.contains("It reads no window contents and takes no screenshots."))
        #expect(desktopRead.contains("A grant from an earlier Koine version that holds desktop:read gets this reach too."))
        let text = try #require(entries.first { $0["capability"] == "workspace:control" }?["disclosure"])
        // The three things the workspace spec requires disclosed.
        #expect(text.contains("any application registered"))
        #expect(text.contains("run a script or follow a location document"))
        #expect(text.contains("desktop:control"))
        // Read states the reach of the two queries it admits, and the limits that make that reach small.
        let read = try #require(entries.last?["disclosure"])
        #expect(read.contains("special locations that macOS names for Koine's own account"))
        #expect(read.contains("applications that Spotlight has indexed on this Mac's disks, on mounted network volumes and in a remote home folder"))
        #expect(read.contains("name, bundle identifier and location"))
        #expect(read.contains("reads no file contents and lists no folder"))
        #expect(read.contains("gives no access to it"))
        #expect(read.contains("workspace:control and desktop:control"))
        // Served whether or not the workspace provider is loaded: this harness has none.
        #expect(!(try await harness.post(Harness.koine, authorization: "Bearer \(manager)")
            .data.map { String(describing: $0) } ?? "").contains("workspace:control"))
        await harness.stop()
    }

    @Test func disclosuresNeedManageAndNothingElseDoes() async throws {
        let (harness, manager, _) = try await managed()
        let reader = try await create(harness, as: manager, label: "reader")
        let reply = try await harness.post(Self.disclosures, authorization: "Bearer \(reader.credential)")
        let extensions = try #require(reply.errors.first?["extensions"] as? [String: Any])
        #expect(extensions["kind"] as? String == "permission")
        #expect(extensions["requiredCapability"] as? String == "koine:manage")
        #expect(reply.data?["koineManagement"] is NSNull)
        await harness.stop()
    }

    // MARK: Listing

    @Test func aManagerListsEveryGrantWithoutSecrets() async throws {
        let (harness, manager, _) = try await managed()
        let reader = try await create(harness, as: manager, label: "reader")
        let doomed = try await create(harness, as: manager, label: "doomed")
        _ = try await harness.post(
            Self.revoke, variables: ["id": doomed.id], authorization: "Bearer \(manager)"
        )

        let reply = try await harness.raw(Self.grants, bearer: manager)
        #expect(reply.status == 200)
        #expect(reply.errors.isEmpty)
        let grants = try await listed(harness, as: manager)
        #expect(grants.map { $0["clientLabel"] as? String } == ["manager", "reader", "doomed"])
        #expect(grants.map { $0["state"] as? String } == ["ACTIVE", "ACTIVE", "REVOKED"])
        #expect(grants[0]["capabilities"] as? [String] == ["koine:manage"])
        #expect(grants.allSatisfy { Set($0.keys) == ["grantId", "clientLabel", "capabilities", "state"] })

        // Neither a secret nor a digest is anywhere in the response bytes.
        let text = String(decoding: reply.body, as: UTF8.self)
        for credential in [manager, reader.credential, doomed.credential] {
            #expect(!text.contains(credential))
            #expect(!text.contains(try #require(Credential.digest(ofPresented: credential))))
        }
        await harness.stop()
    }

    @Test func listingWithoutManageIsDeniedAndSiblingsStillResolve() async throws {
        let (harness, manager, _) = try await managed()
        let reader = try await create(harness, as: manager, label: "reader")

        let reply = try await harness.post(
            "{ koine { contractVersion } management: koineManagement { grants { grantId } } }",
            authorization: "Bearer \(reader.credential)"
        )
        #expect(reply.status == 200)
        let data = try #require(reply.data)
        #expect((data["koine"] as? [String: Any])?["contractVersion"] as? String == "koine-desktop/1")
        #expect(data["management"] is NSNull)
        #expect(reply.errors.count == 1)
        let error = try #require(reply.errors.first)
        #expect(error["path"] as? [String] == ["management"])
        let extensions = try #require(error["extensions"] as? [String: Any])
        #expect(extensions["kind"] as? String == "permission")
        #expect(extensions["permissionClass"] as? String == "capability")
        #expect(extensions["requiredCapability"] as? String == "koine:manage")
        await harness.stop()
    }

    // MARK: Creation over HTTP

    @Test func createGrantOverHTTPRequiresManage() async throws {
        let (harness, manager, _) = try await managed()
        let reader = try await create(harness, as: manager, label: "reader")
        let works = try await harness.post(Harness.koine, authorization: "Bearer \(reader.credential)")
        #expect(works.status == 200)

        let denied = try await harness.post(
            Harness.createGrant, variables: ["label": "sneaky", "capabilities": ["koine:manage"]],
            authorization: "Bearer \(reader.credential)"
        )
        #expect(denied.status == 403)
        #expect(denied.data == nil)
        let extensions = try #require(denied.errors.first?["extensions"] as? [String: Any])
        #expect(extensions["kind"] as? String == "permission")
        #expect(extensions["requiredCapability"] as? String == "koine:manage")
        #expect(extensions["phase"] as? String == "authorization")
        #expect(denied.errors.first?["path"] as? [String] == ["koineCreateGrant"])
        #expect(try await listed(harness, as: manager).count == 2)
        await harness.stop()
    }

    // MARK: Revocation

    @Test func revocationRequiresManage() async throws {
        let (harness, manager, managerId) = try await managed()
        let reader = try await create(harness, as: manager, label: "reader")

        let denied = try await harness.post(
            Self.revoke, variables: ["id": managerId], authorization: "Bearer \(reader.credential)"
        )
        #expect(denied.status == 403)
        let extensions = try #require(denied.errors.first?["extensions"] as? [String: Any])
        #expect(extensions["requiredCapability"] as? String == "koine:manage")
        let stillWorks = try await harness.post(Harness.koine, authorization: "Bearer \(manager)")
        #expect(stillWorks.status == 200)
        await harness.stop()
    }

    @Test func revocationIsIdempotent() async throws {
        let (harness, manager, _) = try await managed()
        let reader = try await create(harness, as: manager, label: "reader")

        var results: [[String: String]] = []
        for _ in 0..<2 {
            let reply = try await harness.post(
                Self.revoke, variables: ["id": reader.id], authorization: "Bearer \(manager)"
            )
            #expect(reply.status == 200)
            #expect(reply.errors.isEmpty)
            results.append(try #require(reply.data?["koineRevokeGrant"] as? [String: String]))
        }
        #expect(results[0] == ["grantId": reader.id, "clientLabel": "reader", "state": "REVOKED"])
        #expect(results[1] == results[0])
        await harness.stop()
    }

    @Test func revokingAnUnknownGrantIsUnavailable() async throws {
        let (harness, manager, _) = try await managed()
        let reply = try await harness.post(
            Self.revoke, variables: ["id": "no-such-grant"], authorization: "Bearer \(manager)"
        )
        #expect(reply.status == 200)
        #expect(reply.data?["koineRevokeGrant"] is NSNull)
        let error = try #require(reply.errors.first)
        #expect(error["path"] as? [String] == ["koineRevokeGrant"])
        #expect((error["extensions"] as? [String: Any])?["kind"] as? String == "unavailable")
        await harness.stop()
    }

    @Test func aRevokedCredentialIs401OnAnExistingConnectionAndAfterRestart() async throws {
        let (harness, manager, _) = try await managed()
        let reader = try await create(harness, as: manager, label: "reader")
        let request = harness.requestBytes(
            headers: ["Authorization": "Bearer \(reader.credential)"],
            body: try Harness.requestBody(Harness.koine, variables: [:])
        )
        let connection = try RawConnection(port: harness.port)
        let exchange: @Sendable () throws -> RawResponse = {
            connection.send(request)
            return try connection.readResponse()
        }

        let before = try await offPool(exchange)
        #expect(before.status == 200)
        #expect(before.headers["connection"] == "keep-alive")
        _ = try await harness.post(
            Self.revoke, variables: ["id": reader.id], authorization: "Bearer \(manager)"
        )
        let after = try await offPool(exchange)
        #expect(after.status == 401)

        try await harness.restart()
        let restarted = try await harness.post(
            Harness.koine, authorization: "Bearer \(reader.credential)"
        )
        #expect(restarted.status == 401)
        let states = try await listed(harness, as: manager).map { $0["state"] as? String }
        #expect(states == ["ACTIVE", "REVOKED"])

        // The durable record itself, read by a fresh store.
        await harness.stop()
        let stored = try SQLiteGrantStore(
            path: harness.directory.appendingPathComponent("grants.sqlite").path
        ).grant(id: reader.id)
        #expect(stored?.state == .revoked)
    }

    @Test func aGrantMayRevokeItself() async throws {
        let (harness, manager, managerId) = try await managed()
        let reply = try await harness.post(
            "mutation($id: ID!) { koineRevokeGrant(grantId: $id) { grantId } }",
            variables: ["id": managerId], authorization: "Bearer \(manager)"
        )
        // The action ran; its output is read under a principal no longer
        // admitted, so the read is refused. That is not evidence against the action.
        #expect(reply.status == 200)
        #expect(reply.data?["koineRevokeGrant"] is NSNull)
        let error = try #require(reply.errors.first)
        #expect(error["path"] as? [String] == ["koineRevokeGrant", "grantId"])
        #expect((error["extensions"] as? [String: Any])?["kind"] as? String == "permission")
        let next = try await harness.post(Harness.koine, authorization: "Bearer \(manager)")
        #expect(next.status == 401)
        await harness.stop()
    }

    @Test func noLaterActionStartsUnderARevokedGrant() async throws {
        let (harness, manager, managerId) = try await managed()
        let witness = try await create(harness, as: manager, label: "witness", capabilities: ["koine:manage"])

        let reply = try await harness.post(
            """
            mutation($id: ID!) {
              first: koineRevokeGrant(grantId: $id) { __typename }
              second: koineCreateGrant(input: { clientLabel: "late", capabilities: [] }) { credential }
            }
            """,
            variables: ["id": managerId], authorization: "Bearer \(manager)"
        )
        // Preflight passed, so the operation executed; the second action was
        // refused at dispatch.
        #expect(reply.status == 200)
        #expect(reply.data?["second"] is NSNull)
        let refusal = try #require(reply.errors.first { ($0["path"] as? [String]) == ["second"] })
        let extensions = try #require(refusal["extensions"] as? [String: Any])
        #expect(extensions["kind"] as? String == "permission")
        #expect(extensions["phase"] as? String == "execution")

        // The first ran and was not undone; the second never began.
        let grants = try await listed(harness, as: witness.credential)
        #expect(grants.map { $0["clientLabel"] as? String } == ["manager", "witness"])
        #expect(grants.map { $0["state"] as? String } == ["REVOKED", "ACTIVE"])
        await harness.stop()
    }

    // MARK: Schema

    /// Serve only what is implemented: management is requests, grants, provider
    /// status, OS permissions and capability disclosures; denial is not served yet.
    @Test func theServedManagementSchemaIsOnlyWhatIsImplemented() async throws {
        let (harness, manager, _) = try await managed()
        let reply = try await harness.post(
            """
            { management: __type(name: "KoineManagement") { fields { name } }
              mutation: __type(name: "Mutation") { fields { name } } }
            """,
            authorization: "Bearer \(manager)"
        )
        func names(_ key: String) -> [String] {
            let fields = (reply.data?[key] as? [String: Any])?["fields"] as? [[String: Any]] ?? []
            return fields.compactMap { $0["name"] as? String }.sorted()
        }
        #expect(names("management") == ["capabilityDisclosures", "grants", "osPermissions", "providers", "requests"])
        #expect(
            names("mutation") == [
                "koineApproveGrantRequest", "koineCreateGrant", "koineDenyGrantRequest",
                "koineRequestGrant", "koineRevokeGrant",
            ]
        )
        await harness.stop()
    }
}
