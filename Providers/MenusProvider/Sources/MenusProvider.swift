import AppKit
import ApplicationServices
import Foundation
import KoineProviderAPI

// build.sh generates `menusSchemaSDL` from schema.graphql.

@objc(KoineMenusProviderFactory)
final class MenusProviderFactory: NSObject, ProviderFactory {
    override required init() { super.init() }

    /// Every field of target capture and the two reads requires menus:read. The press of app items and its receipt
    /// require menus:control. The press of the Apple menu and its receipt require menus:control and desktop:control
    /// (docs/specs/app-menus.md, "Authority, consent and failures"). A nested field's resolver identifier is the key
    /// that it reads from its parent.
    var descriptor: ProviderDescriptor {
        var fields = [
            ProviderFieldRegistration(coordinate: "Query.menusFrontTarget", resolverId: "frontTarget", authority: .read),
            ProviderFieldRegistration(coordinate: "Query.menusTarget", resolverId: "target", authority: .read),
            ProviderFieldRegistration(coordinate: "Query.menusAppMenuBar", resolverId: "appMenuBar", authority: .read),
            ProviderFieldRegistration(coordinate: "Query.menusAppleMenu", resolverId: "appleMenu", authority: .read),
        ]
        let nested: [(type: String, fields: [String])] = [
            ("MenusTarget", ["ref", "name", "bundleIdentifier", "protection"]),
            ("MenusAppMenuBar", ["status", "menus"]),
            ("MenusAppleMenu", ["status", "items"]),
            ("MenusMenu", ["title", "enabled", "items"]),
            ("MenusItem", ["ref", "depth", "title", "separator", "enabled", "ticked", "shortcut", "submenu"]),
            ("MenusShortcut", ["character", "keyCode", "glyph", "modifiers"]),
        ]
        for (type, names) in nested {
            fields += names.map {
                ProviderFieldRegistration(coordinate: "\(type).\($0)", resolverId: "parent.\($0)", authority: .read)
            }
        }
        // A receipt is read under the authority of its press, not menus:read.
        fields += [
            ProviderFieldRegistration(coordinate: "Mutation.menusPressItem", resolverId: "pressItem", authority: .control),
            ProviderFieldRegistration(
                coordinate: "MenusItemPressReceipt.outcome", resolverId: "parent.outcome", authority: .control
            ),
        ]
        // The items of the Apple menu act on the whole Mac, so their press needs desktop:control too, as the Space
        // switch of input does. The additional requirement is why the descriptor declares the feature.
        let desktopControl = [ProviderCapabilityRequirement(providerId: "desktop", kind: .control)]
        fields += [
            ProviderFieldRegistration(
                coordinate: "Mutation.menusPressAppleMenuItem", resolverId: "pressAppleMenuItem", authority: .control,
                additionalRequirements: desktopControl
            ),
            ProviderFieldRegistration(
                coordinate: "MenusAppleMenuPressReceipt.outcome", resolverId: "parent.outcome", authority: .control,
                additionalRequirements: desktopControl
            ),
        ]
        return ProviderDescriptor(
            providerId: "menus", graphQLPrefix: "Menus", schemaSDL: menusSchemaSDL, fields: fields,
            requiredFeatures: [ProviderDescriptor.additionalCapabilitiesFeature]
        )
    }

    func makeProvider() -> any Provider { MenusProvider() }
}

/// A target reference is resolved again against the system on each use. The provider holds the element of each item
/// that a read listed, under the secret key and the session of this run, which it makes when the run starts.
final class MenusProvider: Provider, Sendable {
    private let registry = ItemRegistry<HeldElement>()

    func start() async throws {}

    func stop() async {}

    func resolve(_ request: ResolutionRequest) async -> ResolutionResult {
        let prefix = "parent."
        if request.resolverId.hasPrefix(prefix) {
            let key = String(request.resolverId.dropFirst(prefix.count))
            guard case .object(let parent)? = request.parent, let value = parent[key] else {
                return failed("No parent value.")
            }
            return .success(value)
        }
        switch request.resolverId {
        case "frontTarget": return await frontTarget()
        case "target": return target(request.arguments["process"])
        case "appMenuBar": return read(request.arguments["target"], kind: .appMenuBar)
        case "appleMenu": return read(request.arguments["target"], kind: .appleMenu)
        case "pressItem": return press(request.arguments["item"], kind: .appMenuBar)
        case "pressAppleMenuItem": return press(request.arguments["item"], kind: .appleMenu)
        default: return .failure(ProviderFailure(kind: .unknownResolver, message: "No such resolver."))
        }
    }

    // MARK: Targets

    /// How Koine recognises itself: this process, and the bundle identifier of the application that loaded the
    /// provider.
    private static var koine: KoineIdentity {
        KoineIdentity(pid: getpid(), bundleIdentifier: Bundle.main.bundleIdentifier)
    }

    /// `menusFrontTarget`: the app that macOS reports as active, read as app input reads it. AppKit keeps the value
    /// from the activation notices of macOS, on the main actor.
    /// https://developer.apple.com/documentation/appkit/nsworkspace/frontmostapplication
    private func frontTarget() async -> ResolutionResult {
        guard let pid = await MainActor.run(body: { NSWorkspace.shared.frontmostApplication?.processIdentifier })
        else { return .success(.null) }
        switch processStart(of: pid) {
        case .absent: return .success(.null)
        case .unreadable(let reason): return failed("The process could not be read: \(reason).")
        case .running(let start):
            return capture(ProcessIncarnation(pid: pid, startMicroseconds: start.microsecondsSinceEpoch))
        }
    }

    /// `menusTarget(process:)`: both halves of the identity are compared. A live process identifier with another
    /// start instant is another process, and absent.
    private func target(_ identity: ProviderValue?) -> ResolutionResult {
        guard case .object(let fields)? = identity, case .int(let pid)? = fields["pid"],
            case .string(let text)? = fields["startedAt"]
        else { return invalid("process needs a pid and a startedAt.") }
        guard pid > 0, let pid = Int32(exactly: pid) else {
            return invalid("process.pid must be a positive process identifier.")
        }
        guard let claimed = ProcessStart(canonical: text) else {
            return invalid(
                "process.startedAt must be the process start instant as UTC with six fractional "
                    + "second digits, such as 2026-09-19T01:02:03.000456Z."
            )
        }
        return capture(ProcessIncarnation(pid: pid, startMicroseconds: claimed.microsecondsSinceEpoch))
    }

    private func capture(_ process: ProcessIncarnation) -> ResolutionResult {
        switch Self.lookup(process) {
        case .gone: return .success(.null)
        case .unreadable(let reason): return failed("The process could not be read: \(reason).")
        case .live(let app):
            guard let target = MenusTarget.capture(process, app: app, koine: Self.koine) else { return .success(.null) }
            return .success(
                .object([
                    "ref": target.ref.map(ProviderValue.reference) ?? .null,
                    "name": .string(target.name),
                    "bundleIdentifier": target.bundleIdentifier.map(ProviderValue.string) ?? .null,
                    "protection": .string(target.protection.rawValue),
                ])
            )
        }
    }

    /// The incarnation from the kernel's record of the process, and the app facts from `NSRunningApplication`. A
    /// process that `NSRunningApplication` does not report is live but not an app.
    /// https://developer.apple.com/documentation/appkit/nsrunningapplication/init(processidentifier:)
    private static func lookup(_ process: ProcessIncarnation) -> TargetLookup {
        switch processStart(of: process.pid) {
        case .absent: return .gone
        case .unreadable(let reason): return .unreadable(reason)
        case .running(let start):
            guard start.microsecondsSinceEpoch == process.startMicroseconds else { return .gone }
            guard let running = NSRunningApplication(processIdentifier: process.pid), !running.isTerminated else {
                return .live(app: nil)
            }
            return .live(
                app: AppFacts(
                    localizedName: running.localizedName, executableName: running.executableURL?.lastPathComponent,
                    bundleIdentifier: running.bundleIdentifier
                )
            )
        }
    }

    /// Whether a held process incarnation is still running.
    private static func isLive(_ process: ProcessIncarnation) -> Bool {
        guard case .running(let start) = processStart(of: process.pid) else { return false }
        return start.microsecondsSinceEpoch == process.startMicroseconds
    }

    // MARK: Reads

    /// `menusAppMenuBar` and `menusAppleMenu`. The steps and their order are `MenuRead.perform`. The deadline starts
    /// here, after the engine admitted the request. The consent check asks for nothing: no operation calls
    /// `AXIsProcessTrustedWithOptions` with the prompt option.
    /// https://developer.apple.com/documentation/applicationservices/1460720-axisprocesstrusted
    private func read(_ ref: ProviderValue?, kind: ReadKind) -> ResolutionResult {
        let walk = MenuWalk(deadline: ReadDeadline(start: .now))
        // The core checks the envelope, so a reference here is a koine:// text. Another provider's reference parses
        // as no menus target.
        guard case .reference(let uri)? = ref else { return unavailable(MenuRead.malformed) }
        let result = MenuRead.perform(
            reference: uri, kind: kind, koine: Self.koine,
            consent: { AXIsProcessTrusted() },
            lookup: { Self.lookup($0) },
            walk: { walk.walk($0.pid, kind: kind) }
        )
        switch result {
        case .failure(.permission):
            return .failure(
                .osPermission(
                    "accessibility",
                    message: "Koine has no Accessibility consent, so it read no menu. Allow Koine in System Settings, "
                        + "Privacy & Security, Accessibility."))
        case .failure(.unavailable(let message)): return unavailable(message)
        case .failure(.unreadable(let reason)): return failed("The process could not be read: \(reason).")
        case .failure(.failed(let message)): return failed(message)
        case .success(let (process, snapshot)):
            registry.sweep(isLive: Self.isLive)
            let refs: [[String?]] =
                snapshot.status == .protectedTarget
                ? [] : registry.issue(process: process, kind: kind, snapshot: snapshot)
            return .success(Self.value(snapshot, refs: refs, kind: kind))
        }
    }

    // MARK: Presses

    /// `menusPressItem` and `menusPressAppleMenuItem`. The steps and their order are `MenuPress.perform`. The deadline
    /// starts here, after the engine admitted the request, as at a read. A press adds no activation and no focus call,
    /// and its receipt says only whether Koine pressed the item.
    private func press(_ ref: ProviderValue?, kind: ReadKind) -> ResolutionResult {
        let system = AccessibilityPress(deadline: ReadDeadline(start: .now))
        // The core checks the envelope, so a reference here is a koine:// text. Another provider's reference parses
        // as no menus item.
        guard case .reference(let uri)? = ref else { return unavailable(MenuPress.malformed) }
        let result = MenuPress.perform(
            reference: uri, kind: kind, koine: Self.koine, consent: { AXIsProcessTrusted() }, registry: registry,
            isLive: Self.isLive, system: system
        )
        switch result {
        case .failure(.permission):
            return .failure(
                .osPermission(
                    "accessibility",
                    message: "Koine has no Accessibility consent, so it pressed nothing. Allow Koine in System "
                        + "Settings, Privacy & Security, Accessibility."))
        case .failure(.unavailable(let message)): return unavailable(message)
        case .failure(.unreadable(let reason)): return failed("The process could not be read: \(reason).")
        case .failure(.failed(let message)): return failed(message)
        case .success(let outcome): return .success(.object(["outcome": .string(outcome.value(pressing: kind))]))
        }
    }

    // MARK: Values

    private static func value(_ snapshot: Snapshot<HeldElement>, refs: [[String?]], kind: ReadKind) -> ProviderValue {
        let status = ProviderValue.string(snapshot.status.rawValue)
        let read = snapshot.status == .read
        let menus = zip(snapshot.menus, refs).map { menu, refs in (menu, zip(menu.items, refs).map(value)) }
        switch kind {
        case .appMenuBar:
            return .object([
                "status": status,
                "menus": read
                    ? .list(
                        menus.map { menu, items in
                            .object([
                                "title": .string(menu.title), "enabled": .bool(menu.enabled), "items": .list(items),
                            ])
                        })
                    : .null,
            ])
        case .appleMenu:
            return .object(["status": status, "items": read ? .list(menus.first?.1 ?? []) : .null])
        }
    }

    private static func value(_ item: FlatItem<HeldElement>, ref: String?) -> ProviderValue {
        .object([
            "ref": ref.map(ProviderValue.reference) ?? .null,
            "depth": .int(item.depth),
            "title": .string(item.title),
            "separator": .bool(item.separator),
            "enabled": .bool(item.enabled),
            "ticked": .bool(item.ticked),
            "shortcut": item.shortcut.map(value) ?? .null,
            "submenu": .string(item.submenu.rawValue),
        ])
    }

    private static func value(_ shortcut: Shortcut) -> ProviderValue {
        .object([
            "character": shortcut.character.map(ProviderValue.string) ?? .null,
            "keyCode": shortcut.keyCode.map(ProviderValue.int) ?? .null,
            "glyph": shortcut.glyph.map(ProviderValue.int) ?? .null,
            "modifiers": shortcut.modifiers.map { .list($0.map { .string($0.rawValue) }) } ?? .null,
        ])
    }

    // MARK: Failures

    private func invalid(_ message: String) -> ResolutionResult {
        .failure(ProviderFailure(kind: .invalidInput, message: message))
    }

    private func unavailable(_ message: String) -> ResolutionResult {
        .failure(ProviderFailure(kind: .unavailable, message: message))
    }

    private func failed(_ message: String) -> ResolutionResult {
        .failure(ProviderFailure(kind: .failed, message: message))
    }
}
