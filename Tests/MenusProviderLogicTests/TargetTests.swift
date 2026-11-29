import Testing

@testable import MenusProviderLogic

/// The menus target reference, the rule for an app process and the protection of Koine. The contract is "Targets" in
/// docs/specs/app-menus.md.
struct TargetReferenceTests {
    @Test func aReferenceNamesTheIncarnation() {
        let process = ProcessIncarnation(pid: 812, startMicroseconds: 1_764_300_000_123_456)
        #expect(TargetReference.uri(process) == "koine://menus/target/812/1764300000123456")
        #expect(TargetReference.process("koine://menus/target/812/1764300000123456") == process)
    }

    /// Only a text that the provider produces names a target. An input or a desktop reference is not a menus
    /// reference, and an item reference is not a target.
    @Test(arguments: [
        "koine://input/target/812/1764300000123456",
        "koine://desktop/application/812/1764300000123456",
        "koine://menus/item/812/1764300000123456/0123456789abcdef/1/0123456789abcdef",
        "koine://menus/target/812",
        "koine://menus/target/812/1764300000123456/1",
        "koine://menus/target/0812/1764300000123456",
        "koine://menus/target/+812/1764300000123456",
        "koine://menus/target/0/1764300000123456",
        "koine://menus/target/812/-5",
        "koine://menus/target/99999999999/1",
    ])
    func anyOtherTextIsNoTarget(uri: String) {
        #expect(TargetReference.process(uri) == nil)
    }
}

struct MenusTargetTests {
    static let koine = KoineIdentity(pid: 400, bundleIdentifier: "dev.antony.Koine")
    static let process = ProcessIncarnation(pid: 812, startMicroseconds: 7)

    @Test func anAppIsAnAddressableTargetWithAReference() {
        let app = AppFacts(localizedName: "TextEdit", executableName: "TextEdit", bundleIdentifier: "com.apple.TextEdit")
        let target = MenusTarget.capture(Self.process, app: app, koine: Self.koine)
        #expect(
            target
                == MenusTarget(
                    ref: "koine://menus/target/812/7", name: "TextEdit", bundleIdentifier: "com.apple.TextEdit",
                    protection: .addressable))
    }

    /// Koine refuses itself before it issues a reference: by its process, and by its bundle identifier.
    @Test func koineIsAProtectedTargetWithNoReference() {
        let byProcess = MenusTarget.capture(
            ProcessIncarnation(pid: 400, startMicroseconds: 7),
            app: AppFacts(localizedName: "xctest", executableName: nil, bundleIdentifier: nil), koine: Self.koine)
        #expect(byProcess?.protection == .protected && byProcess?.ref == nil)
        let byBundle = MenusTarget.capture(
            Self.process, app: AppFacts(localizedName: "Koine", executableName: nil, bundleIdentifier: "dev.antony.Koine"),
            koine: Self.koine)
        #expect(byBundle?.protection == .protected && byBundle?.ref == nil)
    }

    @Test func aProcessThatIsNotAnAppIsNoTarget() {
        #expect(MenusTarget.capture(Self.process, app: nil, koine: Self.koine) == nil)
    }
}
