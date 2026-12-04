/// The principal class of a provider bundle. The plugin supplies an
/// NSObject-derived class with an explicit Objective-C name; the host finds it
/// by that name and requires this conformance. Constructing the factory,
/// reading its descriptor and making the provider perform no client action.
public protocol ProviderFactory: AnyObject {
    init()
    var descriptor: ProviderDescriptor { get }
    func makeProvider() -> any Provider
}

/// One provider instance, held by the host for its active lifetime. `start` and
/// `stop` are serialized by the host; `resolve` calls may overlap once `start`
/// has returned. The host calls `resolve` only for a field it has authorized.
public protocol Provider: AnyObject, Sendable {
    func start() async throws
    func resolve(_ request: ResolutionRequest) async -> ResolutionResult
    func stop() async
    /// Framework minor 2. The user revoked the grant of this scope, and the host
    /// committed the revocation before the call. The host calls it once on each
    /// started provider, for each grant that had an admission in the run. A
    /// provider that owns an interaction which outlives one request ends the
    /// interactions of that scope here. A provider that relies on the call
    /// declares `ProviderDescriptor.grantBoundLifetimesFeature`.
    func grantEnded(_ grantScope: String) async
}

// Library evolution lets a resilient protocol gain a requirement that has a default
// implementation, without breaking conformances compiled before it:
// https://github.com/swiftlang/swift/blob/main/docs/LibraryEvolution.rst ("Protocols").
// A conformance compiled against minor 2 binds this requirement, so an older host's
// dynamic loader refuses it (docs/verification/binary-compatibility.md).
extension Provider {
    /// Does nothing, so a provider built for minor 1 works unchanged.
    public func grantEnded(_ grantScope: String) async {}
}
