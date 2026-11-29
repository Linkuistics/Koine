import AppKit
import ApplicationServices
import Foundation
import KoineCore
import Testing

@testable import KoineServer

/// The menus provider as an independently built, signed bundle (G): built by its own build definition, sealed with
/// Koine's identity, placed in the in-application root beside desktop, input and workspace, chosen by the sealed
/// catalogue and loaded by the selection-aware loader, then asked over loopback HTTP (docs/specs/app-menus.md). `task
/// test` builds it.
///
/// **No test reads the menus of an app of this host, and no test presses an item.** A test asks for a read only where
/// Koine reads nothing: without the capability, without consent, for a stale target, for a reference of another
/// provider or kind, for a process that is not an app, and for the Koine process itself. A test asks for a press only
/// where Koine refuses before it presses (G safety): without the capabilities, without consent, for an item reference
/// that names no held element, for a reference of another kind, and for the Koine process. In the test runner, the
/// Koine process is this test process, and Koine recognises it by its process identifier before any lookup. The reads
/// and presses of real apps are the VM acceptance (`menu-bar-acceptance-k6`). Capture reads only the process and the
/// app facts, as in app input.
@Suite struct MenusProviderTests {
    static let appMenuBar = """
        query($target: Reference!) {
          menusAppMenuBar(target: $target) {
            status menus { title enabled items { ref depth title separator enabled ticked submenu
              shortcut { character keyCode glyph modifiers } } } } }
        """

    static let appleMenu = """
        query($target: Reference!) { menusAppleMenu(target: $target) { status items { ref title } } }
        """

    static let captured = """
        query($process: MenusProcessIdentity!) {
          menusTarget(process: $process) { ref name bundleIdentifier protection } }
        """

    static let front = "{ menusFrontTarget { ref name bundleIdentifier protection } }"

    static let pressItem = "mutation($item: Reference!) { menusPressItem(item: $item) { outcome } }"

    static let pressAppleMenuItem = "mutation($item: Reference!) { menusPressAppleMenuItem(item: $item) { outcome } }"

    /// The two capabilities of the press of the Apple menu, in the order of the error.
    static let appleControls = ["menus:control", "desktop:control"]

    /// An item reference that a client could build. It names no element that the provider holds, because only a read
    /// issues a held token, and no test reads the menus of an app.
    static func item(_ pid: pid_t, start: Int64, session: String = "0123456789abcdef", token: Int = 1) -> String {
        "koine://menus/item/\(pid)/\(start)/\(session)/\(token)/0123456789abcdef"
    }

    static func ownItem() throws -> String {
        item(getpid(), start: try InputProviderTests.startMicroseconds(getpid()))
    }

    /// The reply of a press that Koine refused before it pressed. Without consent, that is `os-permission`. With
    /// consent, it is `expected`: an `unavailable` error, or the outcome `PROTECTED_TARGET`.
    static func expectPressRefused(
        _ reply: Harness.Reply, field: String, _ expected: Refusal, sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        guard consented else {
            #expect(reply.data?[field] is NSNull, sourceLocation: sourceLocation)
            let extensions = try InputProviderTests.extensions(reply)
            #expect(extensions["kind"] as? String == "permission", sourceLocation: sourceLocation)
            #expect(extensions["permissionClass"] as? String == "os-permission", sourceLocation: sourceLocation)
            #expect(extensions["osPermission"] as? String == "accessibility", sourceLocation: sourceLocation)
            return
        }
        switch expected {
        case .unavailable:
            #expect(reply.data?[field] is NSNull, sourceLocation: sourceLocation)
            #expect(
                try InputProviderTests.extensions(reply)["kind"] as? String == "unavailable",
                sourceLocation: sourceLocation)
        case .protectedTarget:
            #expect(reply.errors.isEmpty, sourceLocation: sourceLocation)
            let receipt = reply.data?[field] as? [String: Any]
            #expect(receipt?["outcome"] as? String == "PROTECTED_TARGET", sourceLocation: sourceLocation)
        }
    }

    /// The reference that a client could build for an incarnation. A client can build one for any incarnation.
    static func reference(_ pid: pid_t, start: Int64) -> String { "koine://menus/target/\(pid)/\(start)" }

    static func ownReference(addingMicroseconds extra: Int64 = 0) throws -> String {
        reference(getpid(), start: try InputProviderTests.startMicroseconds(getpid()) + extra)
    }

    /// Whether this process holds the Accessibility consent that a read checks first. Without it, every read in this
    /// file reports `os-permission`, and the provider looks at nothing else.
    static var consented: Bool { AXIsProcessTrusted() }

    /// The reply of a read that Koine refused before it read a menu. Without consent, that is `os-permission`. With
    /// consent, it is `expected`: an `unavailable` error, or the status `PROTECTED_TARGET` with no list.
    static func expectRefused(
        _ reply: Harness.Reply, field: String, list: String, _ expected: Refusal,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        guard consented else {
            #expect(reply.data?[field] is NSNull, sourceLocation: sourceLocation)
            let extensions = try InputProviderTests.extensions(reply)
            #expect(extensions["kind"] as? String == "permission", sourceLocation: sourceLocation)
            #expect(extensions["permissionClass"] as? String == "os-permission", sourceLocation: sourceLocation)
            #expect(extensions["osPermission"] as? String == "accessibility", sourceLocation: sourceLocation)
            return
        }
        switch expected {
        case .unavailable:
            #expect(reply.data?[field] is NSNull, sourceLocation: sourceLocation)
            #expect(
                try InputProviderTests.extensions(reply)["kind"] as? String == "unavailable",
                sourceLocation: sourceLocation)
        case .protectedTarget:
            #expect(reply.errors.isEmpty, sourceLocation: sourceLocation)
            let read = reply.data?[field] as? [String: Any]
            #expect(read?["status"] as? String == "PROTECTED_TARGET", sourceLocation: sourceLocation)
            #expect(read?[list] is NSNull, sourceLocation: sourceLocation)
        }
    }

    enum Refusal { case unavailable, protectedTarget }

    // MARK: Loading

    @Test func theSignedBundleLoadsBetweenInputAndWorkspace() async throws {
        let harness = try await DesktopProviderTests.harness()
        #expect(harness.server.providerDiagnostics.isEmpty)
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let reply = try await harness.post(
            "{ koineManagement { providers { provider version schemaVersion state origin selection reason } } }",
            authorization: "Bearer \(manager)"
        )
        #expect(reply.errors.isEmpty)
        let rows = try #require((reply.data?["koineManagement"] as? [String: Any])?["providers"] as? [[String: Any]])
        let menus = try #require(rows.first { $0["provider"] as? String == "menus" }, "menus is missing: \(rows)")
        #expect(menus["state"] as? String == "ACTIVE")
        #expect(menus["origin"] as? String == "BUNDLED")
        #expect(menus["selection"] as? String == "SELECTED")
        #expect(menus["version"] as? String == "1.0.0" && menus["schemaVersion"] as? String == "1.0.0")
        #expect(menus["reason"] is NSNull, "a healthy shipped row carries no reason")
        await harness.stop()
    }

    @Test func itsCapabilitiesArePublished() async throws {
        let harness = try await DesktopProviderTests.harness()
        let credential = try await harness.consoleGrant(label: "c", capabilities: [])
        let reply = try await harness.post("{ koine { availableCapabilities } }", authorization: "Bearer \(credential)")
        let available = try #require((reply.data?["koine"] as? [String: Any])?["availableCapabilities"] as? [String])
        #expect(available.contains("menus:read") && available.contains("menus:control"))
        await harness.stop()
    }

    // MARK: The served contribution

    /// The bundle serves the design word for word: the blocks of the served file after its header comment are the
    /// blocks of the design, in order. They include the two presses and their receipts.
    @Test func theServedSDLIsTheDesign() throws {
        let served = try String(
            contentsOf: WorkspaceProviderTests.repository.appending(path: "Providers/MenusProvider/schema.graphql"),
            encoding: .utf8)
        let design = try String(
            contentsOf: WorkspaceProviderTests.repository.appending(path: "docs/design/menus-schema.graphql"),
            encoding: .utf8)
        func body(_ text: String) -> [String] {
            text.components(separatedBy: "\n\n").dropFirst().map { $0.trimmingCharacters(in: .newlines) }
        }
        #expect(body(served) == body(design))
        #expect(served.contains("  menusPressItem(item: Reference!): MenusItemPressReceipt"))
        #expect(served.contains("  menusPressAppleMenuItem(item: Reference!): MenusAppleMenuPressReceipt"))
    }

    /// The served descriptions state the capability, the passive read, the split of the Apple menu, the unknown
    /// submenu and the deadline.
    @Test func theDescriptionsStateTheReachAndTheLimits() async throws {
        let harness = try await DesktopProviderTests.harness()
        let anyone = try await harness.consoleGrant(label: "anyone", capabilities: [])
        let reply = try await harness.post(
            """
            { q: __type(name: "Query") { fields { name description } } \
            m: __type(name: "Mutation") { fields { name description } } \
            target: __type(name: "MenusTarget") { description } \
            bar: __type(name: "MenusAppMenuBar") { description } \
            item: __type(name: "MenusItem") { description } \
            barStatus: __type(name: "MenusAppMenuBarStatus") { enumValues { name } } \
            appleStatus: __type(name: "MenusAppleMenuStatus") { enumValues { name } } \
            submenu: __type(name: "MenusSubmenu") { enumValues { name } } \
            modifiers: __type(name: "MenusModifier") { enumValues { name } } \
            receipt: __type(name: "MenusItemPressReceipt") { description } \
            appleReceipt: __type(name: "MenusAppleMenuPressReceipt") { description } \
            outcome: __type(name: "MenusItemPressOutcome") { enumValues { name } } \
            appleOutcome: __type(name: "MenusAppleMenuPressOutcome") { enumValues { name } } }
            """,
            authorization: "Bearer \(anyone)"
        )
        #expect(reply.errors.isEmpty)
        let queries = (reply.data?["q"] as? [String: Any])?["fields"] as? [[String: Any]] ?? []
        func description(_ name: String) -> String? {
            queries.first { $0["name"] as? String == name }?["description"] as? String
        }
        for name in ["menusFrontTarget", "menusTarget", "menusAppMenuBar", "menusAppleMenu"] {
            #expect(description(name)?.hasPrefix("menus:read. ") == true, "\(name)")
        }
        let bar = try #require(description("menusAppMenuBar"))
        for phrase in [
            "without the Apple menu", "Koine never opens a menu, brings the app to the front or sends a key.",
            "is UNKNOWN, never empty.", "Item titles can name open windows, recent documents and visited web pages.",
            "A read that does not finish within 4 s fails",
        ] {
            #expect(bar.contains(phrase), "\(phrase)")
        }
        let apple = try #require(description("menusAppleMenu"))
        #expect(apple.contains("its Recent Items submenu can name recent apps and documents"))
        #expect(apple.contains("Koine never opens a menu, brings the app to the front or sends a key."))
        let mutations = (reply.data?["m"] as? [String: Any])?["fields"] as? [[String: Any]] ?? []
        func mutation(_ name: String) -> String? {
            mutations.first { $0["name"] as? String == name }?["description"] as? String
        }
        let press = try #require(mutation("menusPressItem"))
        #expect(press.hasPrefix("menus:control. Presses one item that a read of the app menu bar listed"))
        for phrase in [
            "Koine never brings the app to the front.",
            "only while the menu still lists it, and while the item is enabled with the same title and shortcut.",
            "Every other title and shortcut of that menu must also be the same as in the read.",
            "So a press can run a destructive item, such as Quit or Empty Trash",
            "A client that needs such an item focuses a window of the app first, with a desktop operation.",
            "It then presses the item now at that place.",
        ] {
            #expect(press.contains(phrase), "\(phrase)")
        }
        let applePress = try #require(mutation("menusPressAppleMenuItem"))
        #expect(applePress.hasPrefix("menus:control AND desktop:control. Presses one item that a read of the Apple menu"))
        #expect(applePress.contains("They include Sleep, Restart, Shut Down, Lock Screen and Log Out"))
        #expect(applePress.contains("each have an item that acts at once, without asking."))
        for key in ["receipt", "appleReceipt"] {
            let text = (reply.data?[key] as? [String: Any])?["description"] as? String
            #expect(text?.contains("It says only whether Koine pressed the item.") == true, "\(key)")
        }
        for type in ["target", "bar", "item"] {
            let text = (reply.data?[type] as? [String: Any])?["description"] as? String
            #expect(text?.hasPrefix("All fields require menus:read.") == true, "\(type)")
        }
        func values(_ key: String) -> [String]? {
            ((reply.data?[key] as? [String: Any])?["enumValues"] as? [[String: Any]])?.compactMap { $0["name"] as? String }
        }
        #expect(values("barStatus") == ["READ", "NO_MENU_BAR", "MISPLACED_APPLE_MENU", "PROTECTED_TARGET"])
        #expect(values("appleStatus") == ["READ", "NO_MENU_BAR", "NO_APPLE_MENU", "PROTECTED_TARGET"])
        #expect(values("submenu") == ["NONE", "LISTED", "UNKNOWN"])
        #expect(values("modifiers") == ["COMMAND", "SHIFT", "OPTION", "CONTROL", "FUNCTION"])
        #expect(
            values("outcome") == ["PRESSED", "CHANGED", "HAS_SUBMENU", "DISABLED", "APPLE_MENU_ITEM", "PROTECTED_TARGET"])
        #expect(
            values("appleOutcome") == ["PRESSED", "CHANGED", "HAS_SUBMENU", "DISABLED", "APP_MENU_ITEM", "PROTECTED_TARGET"])
        await harness.stop()
    }

    /// Management serves the menus disclosures beside the others, whether or not a grant holds them. They state the
    /// reach of a read, the Recent Items submenu, the destructive items and the press of the Apple menu.
    @Test func managementServesTheMenusDisclosures() async throws {
        let harness = try await DesktopProviderTests.harness()
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let reply = try await harness.post(
            "{ koineManagement { capabilityDisclosures { capability disclosure } } }", authorization: "Bearer \(manager)"
        )
        #expect(reply.errors.isEmpty)
        let entries = try #require(
            (reply.data?["koineManagement"] as? [String: Any])?["capabilityDisclosures"] as? [[String: String]])
        let served = Dictionary(uniqueKeysWithValues: entries.compactMap { entry in
            entry["capability"].map { ($0, entry["disclosure"] ?? "") }
        })
        #expect(served["menus:read"] == CapabilityDisclosures.menusRead)
        #expect(served["menus:control"] == CapabilityDisclosures.menusControl)
        for phrase in [
            "Titles can name open windows, recent documents and visited web pages.",
            "its Recent Items submenu can name recent apps and documents.",
            "It never opens a menu, brings an app to the front or sends a key, and it reads no menu of Koine.",
        ] {
            #expect(CapabilityDisclosures.menusRead.contains(phrase), "\(phrase)")
        }
        for phrase in [
            "destructive items included, such as Quit, Move to Trash or Empty Trash.",
            "it never presses an item of Koine.",
            "The other titles and shortcuts of its menu must also be unchanged.",
            "With desktop:control too, it presses the items of the Apple menu",
            "Restart, Shut Down and Log Out each have an item that acts at once, without asking.",
        ] {
            #expect(CapabilityDisclosures.menusControl.contains(phrase), "\(phrase)")
        }
        #expect(served["desktop:control"]?.contains("With menus:control in the same grant, it presses the items of the Apple menu") == true)
        await harness.stop()
    }

    // MARK: Authority

    /// Control, input, desktop and empty grants cannot capture or read menus: Koine refuses before it asks the
    /// provider. The read names this test process, which Koine would refuse anyway.
    @Test(arguments: [
        ["menus:control"], ["input:read", "input:control"], ["desktop:read", "desktop:control"], [String](),
    ])
    func aCaptureOrAReadWithoutMenusReadIsRefusedBeforeTheProviderIsAsked(capabilities: [String]) async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: capabilities)
        let ref = try Self.ownReference()
        for (query, variables, field) in [
            (Self.front, [String: Any](), "menusFrontTarget"),
            (Self.appMenuBar, ["target": ref], "menusAppMenuBar"),
            (Self.appleMenu, ["target": ref], "menusAppleMenu"),
        ] {
            let reply = try await harness.post(query, variables: variables, authorization: "Bearer \(client)")
            #expect(reply.data?[field] == nil || reply.data?[field] is NSNull, "\(field)")
            let extensions = try InputProviderTests.extensions(reply)
            #expect(extensions["kind"] as? String == "permission", "\(field)")
            #expect(extensions["permissionClass"] as? String == "capability", "\(field)")
            #expect(extensions["requiredCapability"] as? String == "menus:read", "\(field)")
        }
        await harness.stop()
    }

    /// A grant request that the manager denies gives no grant. Its secret stays status-only, so it cannot read: the
    /// read is null with a permission error at its path, and the provider is not asked.
    @Test func aDeniedRequestCannotRead() async throws {
        let harness = try await DesktopProviderTests.harness()
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let secret = Credential.generate()
        let receipt = try await GrantEnrollmentTests().enrol(harness, secret, capabilities: ["menus:read"])
        let denial = try await harness.post(
            GrantDecisionTests.deny, variables: ["id": receipt.id], authorization: "Bearer \(manager)")
        #expect(denial.errors.isEmpty)
        let reply = try await harness.post(
            Self.appMenuBar, variables: ["target": try Self.ownReference()], authorization: "Bearer \(secret.encoded)")
        #expect(reply.data?["menusAppMenuBar"] is NSNull)
        try GrantEnrollmentTests.expectPermission(try #require(reply.errors.first), path: ["menusAppMenuBar"])
        await harness.stop()
    }

    /// A revoked grant authenticates no longer: its read is a 401, and the provider is not asked.
    @Test func aRevokedGrantCannotRead() async throws {
        let harness = try await DesktopProviderTests.harness()
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let created = try await harness.post(
            Harness.createGrant, variables: ["label": "client", "capabilities": ["menus:read"]],
            authorization: "Bearer \(manager)")
        let grant = try #require(created.data?["koineCreateGrant"] as? [String: Any])
        let credential = try #require(grant["credential"] as? String)
        let id = try #require((grant["grant"] as? [String: Any])?["grantId"] as? String)
        let revoked = try await harness.post(
            "mutation($id: ID!) { koineRevokeGrant(grantId: $id) { grantId } }", variables: ["id": id],
            authorization: "Bearer \(manager)")
        #expect(revoked.errors.isEmpty)
        let reply = try await harness.post(
            Self.appMenuBar, variables: ["target": try Self.ownReference()], authorization: "Bearer \(credential)")
        #expect(reply.status == 401)
        await harness.stop()
    }

    // MARK: Authority of the presses

    /// A press of app items needs menus:control. Read, input, desktop and empty grants are refused before the provider
    /// is asked, so the test presses nothing. The reference names this test process, which Koine would refuse anyway.
    @Test(arguments: [
        ["menus:read"], ["input:read", "input:control"], ["desktop:read", "desktop:control"], [String](),
    ])
    func aPressWithoutMenusControlIsRefusedBeforeTheProviderIsAsked(capabilities: [String]) async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: capabilities)
        let reply = try await harness.post(
            Self.pressItem, variables: ["item": try Self.ownItem()], authorization: "Bearer \(client)")
        #expect(reply.data == nil, "preflight refuses the whole request; nothing ran")
        let error = try #require(reply.errors.first)
        #expect(error["path"] as? [String] == ["menusPressItem"])
        let extensions = try InputProviderTests.extensions(reply)
        #expect(extensions["kind"] as? String == "permission")
        #expect(extensions["permissionClass"] as? String == "capability")
        #expect(extensions["requiredCapability"] as? String == "menus:control")
        await harness.stop()
    }

    /// A press of the Apple menu needs menus:control and desktop:control. Menus control alone, desktop control alone,
    /// read grants and an empty grant are refused in preflight, before the provider is asked. The error carries the
    /// whole ordered set and names the first member that the grant lacks.
    @Test(arguments: [
        (["menus:control"], "desktop:control"),
        (["desktop:control"], "menus:control"),
        (["menus:read", "desktop:read"], "menus:control"),
        (["menus:read", "menus:control", "desktop:read"], "desktop:control"),
        (["input:control", "desktop:control"], "menus:control"),
        ([String](), "menus:control"),
    ])
    func anApplePressWithoutBothControlsIsRefusedBeforeTheProviderIsAsked(
        capabilities: [String], missing: String
    ) async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: capabilities)
        let reply = try await harness.post(
            Self.pressAppleMenuItem, variables: ["item": try Self.ownItem()], authorization: "Bearer \(client)")
        #expect(reply.data == nil, "preflight refuses the whole request; nothing ran")
        let error = try #require(reply.errors.first)
        #expect(error["path"] as? [String] == ["menusPressAppleMenuItem"])
        let extensions = try InputProviderTests.extensions(reply)
        #expect(extensions["kind"] as? String == "permission")
        #expect(extensions["permissionClass"] as? String == "capability")
        #expect(extensions["phase"] as? String == "authorization")
        #expect(extensions["requiredCapability"] as? String == missing)
        #expect(extensions["requiredCapabilities"] as? [String] == Self.appleControls)
        await harness.stop()
    }

    /// A grant request that the manager denies gives no grant, so its secret cannot press: the mutation is refused
    /// with 403, and the provider is not asked.
    @Test func aDeniedRequestCannotPress() async throws {
        let harness = try await DesktopProviderTests.harness()
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let secret = Credential.generate()
        let receipt = try await GrantEnrollmentTests().enrol(harness, secret, capabilities: Self.appleControls)
        let denial = try await harness.post(
            GrantDecisionTests.deny, variables: ["id": receipt.id], authorization: "Bearer \(manager)")
        #expect(denial.errors.isEmpty)
        for (query, field) in [(Self.pressItem, "menusPressItem"), (Self.pressAppleMenuItem, "menusPressAppleMenuItem")] {
            let reply = try await harness.post(
                query, variables: ["item": try Self.ownItem()], authorization: "Bearer \(secret.encoded)")
            #expect(reply.status == 403, "\(field)")
            #expect(reply.data?[field] == nil, "\(field)")
        }
        await harness.stop()
    }

    /// A revoked grant with both controls authenticates no longer: each press is a 401, and the provider is not asked.
    @Test func aRevokedGrantCannotPress() async throws {
        let harness = try await DesktopProviderTests.harness()
        let manager = try await harness.consoleGrant(label: "manager", capabilities: ["koine:manage"])
        let created = try await harness.post(
            Harness.createGrant, variables: ["label": "client", "capabilities": Self.appleControls],
            authorization: "Bearer \(manager)")
        let grant = try #require(created.data?["koineCreateGrant"] as? [String: Any])
        let credential = try #require(grant["credential"] as? String)
        let id = try #require((grant["grant"] as? [String: Any])?["grantId"] as? String)
        let revoked = try await harness.post(
            "mutation($id: ID!) { koineRevokeGrant(grantId: $id) { grantId } }", variables: ["id": id],
            authorization: "Bearer \(manager)")
        #expect(revoked.errors.isEmpty)
        for query in [Self.pressItem, Self.pressAppleMenuItem] {
            let reply = try await harness.post(
                query, variables: ["item": try Self.ownItem()], authorization: "Bearer \(credential)")
            #expect(reply.status == 401)
        }
        await harness.stop()
    }

    // MARK: Capture

    /// A running app with a Dock icon is an addressable target with a menus reference. Capture only reads.
    @Test func aRunningAppIsAnAddressableTarget() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(label: "reader", capabilities: ["menus:read"])
        let running = try #require(
            NSWorkspace.shared.runningApplications.first {
                $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.processIdentifier != getpid()
            },
            "No application is running in this session."
        )
        let pid = running.processIdentifier
        let reply = try await harness.post(
            Self.captured,
            variables: ["process": ["pid": Int(pid), "startedAt": try DesktopProviderTests.startedAt(pid)]],
            authorization: "Bearer \(reader)")
        #expect(reply.errors.isEmpty)
        let target = try #require(reply.data?["menusTarget"] as? [String: Any])
        #expect(target["ref"] as? String == Self.reference(pid, start: try InputProviderTests.startMicroseconds(pid)))
        #expect(target["name"] as? String == running.localizedName)
        #expect(target["bundleIdentifier"] as? String == running.bundleIdentifier)
        #expect(target["protection"] as? String == "ADDRESSABLE")
        await harness.stop()
    }

    /// A child process that is not an app and a live process identifier with another start instant each give null,
    /// with no error.
    @Test func aProcessThatIsNotAnAppOrNotThisIncarnationGivesNull() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(label: "reader", capabilities: ["menus:read"])
        let child = try InputProviderTests.child()
        defer { child.terminate() }
        let pid = child.processIdentifier
        for (subject, startedAt) in [
            ("a child that is not an app", try DesktopProviderTests.startedAt(pid)),
            ("another start instant", try DesktopProviderTests.startedAt(pid, addingMicroseconds: 1)),
        ] {
            let reply = try await harness.post(
                Self.captured, variables: ["process": ["pid": Int(pid), "startedAt": startedAt]],
                authorization: "Bearer \(reader)")
            #expect(reply.errors.isEmpty, "\(subject)")
            #expect(reply.data?["menusTarget"] is NSNull, "\(subject)")
        }
        await harness.stop()
    }

    /// Koine refuses itself before it issues a reference. Here the Koine process is this test process. If macOS
    /// reports the runner as an app, capture gives a protected target with no reference, and otherwise null.
    @Test func theKoineProcessIsAProtectedTargetWithNoReference() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(label: "reader", capabilities: ["menus:read"])
        let reply = try await harness.post(
            Self.captured,
            variables: ["process": ["pid": Int(getpid()), "startedAt": try DesktopProviderTests.startedAt(getpid())]],
            authorization: "Bearer \(reader)")
        #expect(reply.errors.isEmpty)
        if NSRunningApplication(processIdentifier: getpid()) != nil {
            let target = try #require(reply.data?["menusTarget"] as? [String: Any])
            #expect(target["protection"] as? String == "PROTECTED")
            #expect(target["ref"] is NSNull)
        } else {
            #expect(reply.data?["menusTarget"] is NSNull)
        }
        await harness.stop()
    }

    @Test func aMalformedStartInstantIsAnInputError() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(label: "reader", capabilities: ["menus:read"])
        let reply = try await harness.post(
            Self.captured, variables: ["process": ["pid": 1, "startedAt": "2026-11-29 01:02:03"]],
            authorization: "Bearer \(reader)")
        #expect(reply.data?["menusTarget"] == nil || reply.data?["menusTarget"] is NSNull)
        #expect(!reply.errors.isEmpty)
        await harness.stop()
    }

    /// The front app reads under menus:read. It is null, or a target with every field. Capture only reads.
    @Test func theFrontAppIsATargetOrNull() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(label: "reader", capabilities: ["menus:read"])
        let reply = try await harness.post(Self.front, authorization: "Bearer \(reader)")
        #expect(reply.errors.isEmpty)
        if let target = reply.data?["menusFrontTarget"] as? [String: Any] {
            #expect(target["name"] is String)
            let protection = target["protection"] as? String
            #expect(protection == "ADDRESSABLE" || protection == "PROTECTED")
            #expect((target["ref"] is NSNull) == (protection == "PROTECTED"))
        } else {
            #expect(reply.data?["menusFrontTarget"] is NSNull)
        }
        await harness.stop()
    }

    // MARK: Reads that read nothing (G safety)

    /// A read through a reference that names the Koine process reports PROTECTED_TARGET with no list, in both reads.
    /// Koine recognises its own process before any lookup, so no read of this process happens.
    @Test func aReadOfTheKoineProcessIsProtected() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(label: "reader", capabilities: ["menus:read"])
        let ref = try Self.ownReference()
        let bar = try await harness.post(Self.appMenuBar, variables: ["target": ref], authorization: "Bearer \(reader)")
        try Self.expectRefused(bar, field: "menusAppMenuBar", list: "menus", .protectedTarget)
        let apple = try await harness.post(Self.appleMenu, variables: ["target": ref], authorization: "Bearer \(reader)")
        try Self.expectRefused(apple, field: "menusAppleMenu", list: "items", .protectedTarget)
        await harness.stop()
    }

    /// A stale target is unavailable. The reference names this test process with another start instant, so no live
    /// process holds it.
    @Test func aStaleTargetIsUnavailable() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(label: "reader", capabilities: ["menus:read"])
        let ref = try Self.ownReference(addingMicroseconds: 1)
        let reply = try await harness.post(Self.appMenuBar, variables: ["target": ref], authorization: "Bearer \(reader)")
        try Self.expectRefused(reply, field: "menusAppMenuBar", list: "menus", .unavailable)
        await harness.stop()
    }

    /// A process that is not an app is unavailable at a read, as it is null at capture.
    @Test func aProcessThatIsNotAnAppIsUnavailable() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(label: "reader", capabilities: ["menus:read"])
        let child = try InputProviderTests.child()
        defer { child.terminate() }
        let pid = child.processIdentifier
        let reply = try await harness.post(
            Self.appleMenu, variables: ["target": Self.reference(pid, start: try InputProviderTests.startMicroseconds(pid))],
            authorization: "Bearer \(reader)")
        try Self.expectRefused(reply, field: "menusAppleMenu", list: "items", .unavailable)
        await harness.stop()
    }

    /// An item reference is not a target, and neither is a reference of another provider. Using an input or desktop
    /// reference needs that provider's read capability too, and then it names no menus target.
    @Test func aReferenceOfAnotherKindIsUnavailable() async throws {
        let harness = try await DesktopProviderTests.harness()
        let reader = try await harness.consoleGrant(
            label: "reader", capabilities: ["menus:read", "input:read", "desktop:read"])
        let start = try InputProviderTests.startMicroseconds(getpid())
        for ref in [
            "koine://menus/item/\(getpid())/\(start)/0123456789abcdef/1/0123456789abcdef",
            "koine://input/target/\(getpid())/\(start)",
            "koine://desktop/application/\(getpid())/\(start)",
        ] {
            let reply = try await harness.post(
                Self.appMenuBar, variables: ["target": ref], authorization: "Bearer \(reader)")
            try Self.expectRefused(reply, field: "menusAppMenuBar", list: "menus", .unavailable)
        }
        await harness.stop()
    }

    // MARK: Presses that press nothing (G safety)

    /// A press through a reference that names the Koine process gives the outcome PROTECTED_TARGET in both presses.
    /// Koine refuses its own process before the search for a held element, so the refusal holds for this built
    /// reference, which names no held element.
    @Test func aPressOfTheKoineProcessIsProtected() async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: Self.appleControls)
        let item = try Self.ownItem()
        let press = try await harness.post(Self.pressItem, variables: ["item": item], authorization: "Bearer \(client)")
        try Self.expectPressRefused(press, field: "menusPressItem", .protectedTarget)
        let apple = try await harness.post(
            Self.pressAppleMenuItem, variables: ["item": item], authorization: "Bearer \(client)")
        try Self.expectPressRefused(apple, field: "menusPressAppleMenuItem", .protectedTarget)
        await harness.stop()
    }

    /// An item reference that names no held element is unavailable in both presses. It is stale: no read of this run
    /// issued it, so the provider holds nothing for its session and token. It names another process than Koine, a
    /// running app if there is one, so the press reaches the search for a held element.
    @Test func aStaleItemIsUnavailable() async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: Self.appleControls)
        let pid = NSWorkspace.shared.runningApplications.first {
            $0.activationPolicy == .regular && $0.processIdentifier != getpid()
        }?.processIdentifier ?? 1
        let item = Self.item(pid, start: try InputProviderTests.startMicroseconds(pid), token: 7)
        for (query, field) in [(Self.pressItem, "menusPressItem"), (Self.pressAppleMenuItem, "menusPressAppleMenuItem")] {
            let reply = try await harness.post(query, variables: ["item": item], authorization: "Bearer \(client)")
            try Self.expectPressRefused(reply, field: field, .unavailable)
        }
        await harness.stop()
    }

    /// A target reference is not an item, and neither is a reference of another provider. Using an input reference
    /// needs input:control too, and then it names no menus item. Each is unavailable, and Koine presses nothing.
    @Test func aReferenceOfAnotherKindIsNoItem() async throws {
        let harness = try await DesktopProviderTests.harness()
        let client = try await harness.consoleGrant(label: "client", capabilities: Self.appleControls + ["input:control"])
        let start = try InputProviderTests.startMicroseconds(getpid())
        for ref in ["koine://menus/target/\(getpid())/\(start)", "koine://input/target/\(getpid())/\(start)"] {
            let reply = try await harness.post(Self.pressItem, variables: ["item": ref], authorization: "Bearer \(client)")
            try Self.expectPressRefused(reply, field: "menusPressItem", .unavailable)
        }
        await harness.stop()
    }
}
