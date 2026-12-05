import Foundation
import Testing
@testable import AmikaCore

/// AppGroupResolver: the App Group as the signing granted it (WatchBridge renames it to group.<bundle id>.<TEAM ID>).
/// Made-up prefix and team ID; no real profile.
@Suite("App Group as granted by the signing profile (phone-ship round 4)")
struct AppGroupResolverTests {
    static let built = "group.com.example.amikawatch"

    /// A profile as Apple ships one: binary CMS bytes around an XML plist.
    static func profile(groups: [String]?) -> Data {
        var entitlements: [String: Any] = ["application-identifier": "TEAM123456.com.example.amikawatch",
                                           "get-task-allow": true]
        if let groups { entitlements["com.apple.security.application-groups"] = groups }
        let plist = try! PropertyListSerialization.data(fromPropertyList: ["Name": "made up", "Entitlements": entitlements],
                                                        format: .xml, options: 0)
        return Data([0x30, 0x82, 0x1d, 0x9f, 0x06, 0x09]) + plist + Data([0xa0, 0x82, 0x0b, 0x00, 0x00])
    }

    @Test func xcodeOrAPaidTeamKeepsTheBuiltGroup() {
        let granted = AppGroupResolver.grantedGroups(profile: Self.profile(groups: [Self.built]))
        #expect(granted == [Self.built])
        #expect(AppGroupResolver.resolve(built: Self.built, granted: granted) == Self.built)
    }

    @Test func watchBridgesRenamedGroupIsFoundInTheAppAndEveryExtension() {
        // WatchBridge: group.<main bundle id>.<TEAM ID>, the same name on every App ID it registers.
        let renamed = "group.com.example.amikawatch.TEAM123456"
        for _ in ["app", "widgets", "watch app", "complication"] {
            let granted = AppGroupResolver.grantedGroups(profile: Self.profile(groups: [renamed]))
            #expect(AppGroupResolver.resolve(built: Self.built, granted: granted) == renamed)
        }
        // A name that only starts like ours without the dot is not ours.
        #expect(AppGroupResolver.resolve(built: Self.built, granted: ["group.com.example.amikawatchX", renamed]) == renamed)
    }

    @Test func noProfileOrNoGroupKeepsTodaysBehaviour() {
        #expect(AppGroupResolver.grantedGroups(profile: nil).isEmpty)
        #expect(AppGroupResolver.grantedGroups(profile: Data("not a profile".utf8)).isEmpty)
        // A Watch App ID that refused the group (WatchBridge only warns): the profile has none.
        #expect(AppGroupResolver.grantedGroups(profile: Self.profile(groups: nil)).isEmpty)
        #expect(AppGroupResolver.resolve(built: Self.built, granted: []) == Self.built)
        #expect(AppGroupResolver.resolve(built: nil, granted: []) == nil)
    }

    @Test func anotherSingleGrantedGroupIsUsedAndSeveralUnrelatedAreNot() {
        #expect(AppGroupResolver.resolve(built: Self.built, granted: ["group.other.TEAM"]) == "group.other.TEAM")
        #expect(AppGroupResolver.resolve(built: Self.built, granted: ["group.a", "group.b"]) == Self.built)
        #expect(AppGroupResolver.resolve(built: nil, granted: ["group.only"]) == "group.only")
    }

    @Test func aBundleWithoutAProfileReadsAsNone() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("bundle-\(UUID().uuidString)")
        #expect(AppGroupResolver.grantedGroups(bundleURL: folder).isEmpty)
    }
}
