import AppKit
import ApplicationServices
import Foundation
import KoineProviderAPI

// build.sh generates `inputSchemaSDL` from schema.graphql.

@objc(KoineInputProviderFactory)
final class InputProviderFactory: NSObject, ProviderFactory {
    override required init() { super.init() }

    var descriptor: ProviderDescriptor {
        var fields = [
            ProviderFieldRegistration(coordinate: "Query.inputFrontTarget", resolverId: "frontTarget", authority: .read),
            ProviderFieldRegistration(coordinate: "Query.inputTarget", resolverId: "target", authority: .read),
        ]
        // A nested field's resolver identifier is the key that it reads from its parent.
        fields += ["ref", "name", "bundleIdentifier", "protection"].map {
            ProviderFieldRegistration(coordinate: "InputTarget.\($0)", resolverId: "parent.\($0)", authority: .read)
        }
        // The receipt is read under the authority of the action, not input:read.
        fields += [
            ProviderFieldRegistration(
                coordinate: "Mutation.inputSendKeystroke", resolverId: "sendKeystroke", authority: .control
            ),
            ProviderFieldRegistration(
                coordinate: "InputKeystrokeReceipt.outcome", resolverId: "parent.outcome", authority: .control
            ),
        ]
        // The Space switch and its receipt need input:control and desktop:control (docs/specs/app-input.md,
        // "Authority, consent and failures"). The additional requirement is why the descriptor declares the feature.
        let desktopControl = [ProviderCapabilityRequirement(providerId: "desktop", kind: .control)]
        fields += [
            ProviderFieldRegistration(
                coordinate: "Mutation.inputSwitchSpace", resolverId: "switchSpace", authority: .control,
                additionalRequirements: desktopControl
            ),
            ProviderFieldRegistration(
                coordinate: "InputSpaceSwitchReceipt.outcome", resolverId: "parent.outcome", authority: .control,
                additionalRequirements: desktopControl
            ),
        ]
        // The five hold operations and every field of their receipt need input:control (docs/specs/app-input.md,
        // "Authority, consent and failures").
        fields += [
            ("Mutation.inputStartHold", "startHold"), ("Mutation.inputStepHold", "stepHold"),
            ("Mutation.inputRenewHold", "renewHold"), ("Mutation.inputConfirmHold", "confirmHold"),
            ("Mutation.inputCancelHold", "cancelHold"),
            ("InputHoldReceipt.outcome", "parent.outcome"), ("InputHoldReceipt.hold", "parent.hold"),
            ("InputHoldReceipt.end", "parent.end"), ("InputHoldEnd.reason", "parent.reason"),
            ("InputHoldEnd.cleanup", "parent.cleanup"),
        ].map { ProviderFieldRegistration(coordinate: $0.0, resolverId: $0.1, authority: .control) }
        // A host without input-disclosures-v1 states a narrower input:control, so it refuses this release before
        // load (docs/adr/native-workspace-requires-disclosure-capable-host.md). A host without
        // grant-bound-lifetimes-v1 never reports a revocation, so it refuses this release before load too
        // (docs/specs/machine.md, "Grant-bound lifetimes").
        return ProviderDescriptor(
            providerId: "input", graphQLPrefix: "Input", schemaSDL: inputSchemaSDL, fields: fields,
            requiredFeatures: [
                ProviderDescriptor.additionalCapabilitiesFeature, ProviderDescriptor.grantBoundLifetimesFeature,
                inputDisclosuresFeature,
            ]
        )
    }

    func makeProvider() -> any Provider { InputProvider() }
}

/// The host feature that says the native grant views and the management catalogue of the host state the
/// `input:control` text of Koine 0.9.0, with the reach of a hold (docs/specs/app-input.md, "Versions and composition").
let inputDisclosuresFeature = "input-disclosures-v1"

/// Every reference is resolved again against the system on each use. The one state between calls is the hold, which
/// the driver keeps on the main actor.
final class InputProvider: Provider, Sendable {
    private let holds = HoldDriver()

    func start() async throws {
        await MainActor.run { holds.observe() }
    }

    /// The host calls this when Koine quits in order. It ends an open hold as a cancel.
    func stop() async {
        await MainActor.run { holds.stop() }
    }

    /// The host calls this after it commits the revocation of a grant. It ends the open hold of that grant as a
    /// cancel, and later Starts of that grant open no hold (docs/specs/app-input.md, "The grant binding").
    func grantEnded(_ grantScope: String) async {
        await MainActor.run { holds.grantEnded(grantScope) }
    }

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
        case "sendKeystroke":
            return sendKeystroke(
                request.arguments["target"], key: request.arguments["key"], modifiers: request.arguments["modifiers"]
            )
        case "switchSpace": return await switchSpace(request.arguments["number"])
        case "startHold": return await startHold(request.arguments, scope: request.grantScope)
        case "stepHold":
            guard let chord = Self.chord(request.arguments["chord"]) else {
                return failed("The argument is not a chord, so Koine sent nothing.")
            }
            return await callHold(.step(chord), request.arguments["hold"])
        case "renewHold": return await callHold(.renew, request.arguments["hold"])
        case "confirmHold": return await callHold(.confirm, request.arguments["hold"])
        case "cancelHold": return await callHold(.cancel, request.arguments["hold"])
        default: return .failure(ProviderFailure(kind: .unknownResolver, message: "No such resolver."))
        }
    }

    // MARK: Targets

    /// How Koine recognises itself: this process, and the bundle identifier of the application that loaded the
    /// provider.
    static var koine: KoineIdentity {
        KoineIdentity(pid: getpid(), bundleIdentifier: Bundle.main.bundleIdentifier)
    }

    /// `inputFrontTarget`: the app that macOS reports as active, read as Modaliser reads it. AppKit keeps the value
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

    /// `inputTarget(process:)`: both halves of the identity are compared. A live process identifier with another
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
            guard let target = InputTarget.capture(process, app: app, koine: Self.koine) else { return .success(.null) }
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
    static func lookup(_ process: ProcessIncarnation) -> TargetLookup {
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

    // MARK: Chords

    /// `inputSendKeystroke`: one chord into the event stream of the target process. The steps and their order are
    /// `Keystroke.perform`. The core passes an enum argument as its name, a string.
    private func sendKeystroke(_ ref: ProviderValue?, key: ProviderValue?, modifiers: ProviderValue?)
        -> ResolutionResult
    {
        guard case .string(let name)? = key, let key = InputKey(rawValue: name) else {
            return failed("The argument is not a key, so Koine sent nothing.")
        }
        guard let list = Self.modifiers(modifiers) else {
            return failed("The argument is not a list of modifiers, so Koine sent nothing.")
        }
        // The core checks the envelope, so a reference here is a koine:// text. Another provider's reference parses
        // as no input target. The post is CGEventPostToPid, which the SDK header CGEvent.h describes as a post
        // "immediately before any event taps instantiated for the specified process".
        // https://developer.apple.com/documentation/coregraphics/cgevent/posttopid(_:)
        guard case .reference(let uri)? = ref else { return unavailable(Keystroke.malformed) }
        let result = Keystroke.perform(
            reference: uri, key: key, modifiers: list, koine: Self.koine,
            consent: { Self.postingConsent() },
            lookup: { Self.lookup($0) },
            create: { Self.events($0) },
            post: { event, pid in event.postToPid(pid) }
        )
        switch result {
        case .success(let outcome): return .success(.object(["outcome": .string(outcome.rawValue)]))
        case .failure(.permission(let message)): return .failure(.osPermission("accessibility", message: message))
        case .failure(.unavailable(let message)): return unavailable(message)
        case .failure(.unreadable(let reason)): return failed("The process could not be read: \(reason).")
        case .failure(.eventNotCreated):
            return failed("macOS did not create the keyboard events, so Koine sent nothing.")
        }
    }

    /// The keyboard events of a chord, each from one event source with the combined session state, as Modaliser
    /// and the route probe create them. Koine puts no tag in the events. Nil when macOS does not create the source or
    /// an event.
    /// https://developer.apple.com/documentation/coregraphics/cgevent/init(keyboardeventsource:virtualkey:keydown:)
    static func events(_ chord: [ChordEvent]) -> [CGEvent]? {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return nil }
        var events: [CGEvent] = []
        for item in chord {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: item.keyCode, keyDown: item.keyDown)
            else { return nil }
            event.flags = CGEventFlags(rawValue: item.flags)
            events.append(event)
        }
        return events
    }

    // MARK: Holds

    /// `inputStartHold`. The steps and their order are `Holds.start`, in one turn of the main actor with the posts.
    private func startHold(_ arguments: [String: ProviderValue], scope: String) async -> ResolutionResult {
        guard let modifiers = Self.modifiers(arguments["modifiers"]) else {
            return failed("The argument is not a list of modifiers, so Koine sent nothing.")
        }
        guard let opening = Self.chord(arguments["opening"]), let cancel = Self.chord(arguments["cancel"]) else {
            return failed("The argument is not a chord, so Koine sent nothing.")
        }
        guard case .string(let name)? = arguments["route"], let route = HoldRoute(rawValue: name) else {
            return failed("The argument is not a route, so Koine sent nothing.")
        }
        // The core checks the envelope, so a reference here is a koine:// text. Another provider's reference parses
        // as no input target.
        guard case .reference(let uri)? = arguments["target"] else { return unavailable(Keystroke.malformed) }
        let koine = Self.koine
        let result = await MainActor.run {
            holds.start(
                target: uri, modifiers: modifiers, opening: opening, cancel: cancel, route: route, scope: scope,
                koine: koine
            )
        }
        return receipt(result)
    }

    /// `inputStepHold`, `inputRenewHold`, `inputConfirmHold` and `inputCancelHold`. The steps and their order are
    /// `Holds.call`, in one turn of the main actor with the posts.
    private func callHold(_ call: HoldCall, _ hold: ProviderValue?) async -> ResolutionResult {
        guard case .reference(let uri)? = hold else { return unavailable(Holds.malformed) }
        return receipt(await MainActor.run { holds.call(call, hold: uri) })
    }

    private func receipt(_ result: Result<HoldReceipt, HoldFailure>) -> ResolutionResult {
        switch result {
        case .success(let receipt):
            let end = receipt.end.map { end -> ProviderValue in
                .object(["reason": .string(end.reason.rawValue), "cleanup": .string(end.cleanup.rawValue)])
            }
            return .success(
                .object([
                    "outcome": .string(receipt.outcome.rawValue),
                    "hold": receipt.hold.map(ProviderValue.reference) ?? .null,
                    "end": end ?? .null,
                ])
            )
        case .failure(.invalidModifiers): return invalid("modifiers must name at least one modifier to hold.")
        case .failure(.permission(let message)): return .failure(.osPermission("accessibility", message: message))
        case .failure(.unavailable(let message)): return unavailable(message)
        case .failure(.unreadable(let reason)): return failed("The process could not be read: \(reason).")
        case .failure(.eventNotCreated):
            return failed("macOS did not create the keyboard events, so Koine sent nothing.")
        }
    }

    /// A list of `InputModifier` values, as the core passes enum values: their names, as strings.
    private static func modifiers(_ value: ProviderValue?) -> [InputModifier]? {
        guard case .list(let values)? = value else { return nil }
        var list: [InputModifier] = []
        for value in values {
            guard case .string(let name) = value, let modifier = InputModifier(rawValue: name) else { return nil }
            list.append(modifier)
        }
        return list
    }

    /// An `InputChord` object: a key and the modifiers that the chord adds.
    private static func chord(_ value: ProviderValue?) -> HoldChord? {
        guard case .object(let fields)? = value, case .string(let name)? = fields["key"],
            let key = InputKey(rawValue: name), let modifiers = modifiers(fields["modifiers"])
        else { return nil }
        return HoldChord(key: key, modifiers: modifiers)
    }

    // MARK: Space switching

    /// `inputSwitchSpace`: Control and a digit at the HID event tap, so that macOS catches the shortcut "Switch to
    /// Desktop N". It never uses `CGEventPostToPid`, which skips the system shortcuts. The steps and their order are
    /// `SpaceSwitch.perform`. They run in one turn of the main actor, so AppKit cannot update the front app between
    /// the check of the front app and the posts.
    /// https://developer.apple.com/documentation/coregraphics/cgevent/post(tap:)
    private func switchSpace(_ argument: ProviderValue?) async -> ResolutionResult {
        guard case .int(let number)? = argument, (1...9).contains(number) else {
            return invalid("number must be a Mission Control desktop from 1 to 9.")
        }
        let koine = Self.koine
        let result = await MainActor.run {
            SpaceSwitch.perform(
                number: number, koine: koine,
                consent: { Self.postingConsent() },
                shortcuts: { symbolicHotKeys() },
                desktops: { managedDisplaySpaces() },
                create: { Self.events($0) },
                front: {
                    NSWorkspace.shared.frontmostApplication.map {
                        FrontApp(pid: $0.processIdentifier, bundleIdentifier: $0.bundleIdentifier)
                    }
                },
                post: { $0.post(tap: .cghidEventTap) }
            )
        }
        switch result {
        case .success(let outcome): return .success(.object(["outcome": .string(outcome.rawValue)]))
        case .failure(.invalidNumber): return invalid("number must be a Mission Control desktop from 1 to 9.")
        case .failure(.permission(let message)): return .failure(.osPermission("accessibility", message: message))
        case .failure(.shortcutUnreadable):
            return failed(
                "The shortcut setting for Mission Control desktop \(number) has a form that Koine does not read, "
                    + "so Koine posted nothing.")
        case .failure(.desktopsUncountable):
            return failed("Koine could not count the Mission Control desktops, so it posted nothing.")
        case .failure(.eventNotCreated):
            return failed("macOS did not create the keyboard events, so Koine posted nothing.")
        }
    }

    /// The two checks before Koine posts an event, as the media keys make them. Neither asks for consent: no
    /// operation calls `CGRequestPostEventAccess`, which can prompt. The route probe established that a post to a
    /// process needs posting access, as the post at the HID event tap does (docs/verification/keystroke-route-vm.md).
    /// https://developer.apple.com/documentation/applicationservices/1460720-axisprocesstrusted
    /// https://developer.apple.com/documentation/coregraphics/cgpreflightposteventaccess()
    static func postingConsent() -> PostingConsent {
        PostingConsent(accessibility: AXIsProcessTrusted(), posting: CGPreflightPostEventAccess())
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
