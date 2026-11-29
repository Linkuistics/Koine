/// The menus target and its protection (docs/specs/app-menus.md, "Targets"). The provider reads the process, the app
/// facts and the identity of Koine, and it passes them here as plain values. Nothing here reads the system. Capture
/// works as in app input, with the same name, the same test for an app and the same protected target.

/// One run of one process: a process identifier names it only together with its start instant.
struct ProcessIncarnation: Equatable, Hashable, Sendable {
    let pid: Int32
    let startMicroseconds: Int64
}

/// The remainder of a `koine://menus/target/…` reference, which only this provider reads. A menus target is its
/// process incarnation, `koine://menus/target/<pid>/<start>`, with the start instant in whole microseconds since the
/// Unix epoch. It is not an input or a desktop reference, and no reference converts to another.
enum TargetReference {
    static let prefix = "koine://menus/target/"

    static func uri(_ process: ProcessIncarnation) -> String {
        "\(prefix)\(process.pid)/\(process.startMicroseconds)"
    }

    /// Nil unless `uri` is exactly a text that `uri(_:)` produces.
    static func process(_ uri: String) -> ProcessIncarnation? {
        guard uri.hasPrefix(prefix) else { return nil }
        let parts = uri.dropFirst(prefix.count).split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, let process = ProcessIncarnation(pid: parts[0], start: parts[1]) else { return nil }
        // No leading zeros, signs or spaces: one incarnation has one reference.
        guard self.uri(process) == uri else { return nil }
        return process
    }
}

extension ProcessIncarnation {
    /// The incarnation from the two decimal parts of a reference. Nil unless the process identifier is positive and
    /// the start instant is not negative.
    init?(pid: Substring, start: Substring) {
        guard let pid = Int32(pid), pid > 0, let start = Int64(start), start >= 0 else { return nil }
        self.init(pid: pid, startMicroseconds: start)
    }
}

/// How Koine recognises itself: the process identifier of the Koine process and the bundle identifier of Koine. A
/// host with no bundle identifier, such as a test runner, is recognised by its process identifier alone.
struct KoineIdentity: Equatable, Sendable {
    let pid: Int32
    let bundleIdentifier: String?
}

/// The values of `MenusTargetProtection`.
enum TargetProtection: String, Equatable, Sendable {
    case addressable = "ADDRESSABLE"
    case protected = "PROTECTED"

    /// Koine refuses one protected target, Koine itself: its own process, and any process with the bundle identifier
    /// of Koine. A press in the Settings window of Koine could approve the grant request of the client that sends it.
    /// Every other app is a target under the capabilities.
    static func of(pid: Int32, bundleIdentifier: String?, koine: KoineIdentity) -> TargetProtection {
        if pid == koine.pid { return .protected }
        if let own = koine.bundleIdentifier, bundleIdentifier == own { return .protected }
        return .addressable
    }
}

/// The facts of an app process, as `NSRunningApplication` reports them.
struct AppFacts: Equatable, Sendable {
    let localizedName: String?
    let executableName: String?
    let bundleIdentifier: String?

    /// The localised name that macOS reports. When macOS reports none, the name of the executable.
    var name: String { localizedName ?? executableName ?? "" }
}

/// What the provider found for a process incarnation.
enum TargetLookup: Equatable, Sendable {
    /// The incarnation is live. `app` is nil when macOS does not report the process as an app.
    case live(app: AppFacts?)
    /// No process has this process identifier and start instant.
    case gone
    /// The kernel did not answer for the process. The value is the reason.
    case unreadable(String)
}

/// A menus target, as `MenusTarget` serves it.
struct MenusTarget: Equatable, Sendable {
    /// Nil exactly when the protection is `protected`.
    let ref: String?
    let name: String
    let bundleIdentifier: String?
    let protection: TargetProtection

    /// The target for a capture. Nil when the process is not an app, because a target is always an app. A protected
    /// target has no reference, so Koine refuses itself before it issues one.
    static func capture(_ process: ProcessIncarnation, app: AppFacts?, koine: KoineIdentity) -> MenusTarget? {
        guard let app else { return nil }
        let protection = TargetProtection.of(pid: process.pid, bundleIdentifier: app.bundleIdentifier, koine: koine)
        return MenusTarget(
            ref: protection == .addressable ? TargetReference.uri(process) : nil,
            name: app.name, bundleIdentifier: app.bundleIdentifier, protection: protection
        )
    }
}
