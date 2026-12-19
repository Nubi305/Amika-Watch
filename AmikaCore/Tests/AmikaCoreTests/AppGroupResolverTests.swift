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

    /// A made-up signed bundle: a folder with the profile WatchBridge would embed.
    static func bundle(groups: [String]?) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("bundle-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let groups { try profile(groups: groups).write(to: folder.appendingPathComponent("embedded.mobileprovision")) }
        return folder
    }

    @Test func appWidgetsWatchAppAndComplicationResolveToOneGroupAndTheMacKeepsTheBuiltName() throws {
        let renamed = "group.com.example.amikawatch.TEAM123456"
        // WatchBridge signs each bundle with its own profile; all of them carry the one group it registered.
        let targets = try ["AmikaPhone.app", "AmikaWidgets.appex", "AmikaWatch.app", "AmikaComplication.appex"]
            .map { _ in try Self.bundle(groups: [renamed]) }
        let groups = Set(targets.map { AppGroupResolver.group(built: Self.built, bundleURL: $0) })
        #expect(groups == [renamed])
        // The Mac (and an App Store build): no embedded.mobileprovision, so the built name.
        #expect(AppGroupResolver.group(built: Self.built, bundleURL: try Self.bundle(groups: nil)) == Self.built)
        // Xcode or a paid team: the profile grants the built name.
        #expect(AppGroupResolver.group(built: Self.built, bundleURL: try Self.bundle(groups: [Self.built])) == Self.built)
        // No Info.plist key and no profile: no group; PetStore then uses the app's own defaults (never a crash).
        #expect(AppGroupResolver.group(built: nil, bundleURL: try Self.bundle(groups: nil)) == nil)
    }

    /// The guard: no target names the group outside PetStore.groupID (which resolves through AppGroupResolver).
    @Test func noTargetReadsTheGroupNameOutsideTheOneLookup() throws {
        let repo = DeleteAllTests.repo
        let folders = ["AmikaPhone", "AmikaWatch", "AmikaWidgets", "AmikaComplication", "AmikaShare", "AmikaMac", "Shared"]
        var offenders: [String] = []
        for folder in folders {
            guard let files = FileManager.default.enumerator(at: repo.appendingPathComponent(folder),
                                                             includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in files where url.pathExtension == "swift" {
                let path = folder + "/" + url.path.components(separatedBy: "/\(folder)/").last!
                let text = try String(contentsOf: url, encoding: .utf8)
                for (n, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                    let code = line.components(separatedBy: "//").first ?? ""
                    let readsKey = code.contains("\"AmikaAppGroup\"")
                    let opensGroup = code.contains("forSecurityApplicationGroupIdentifier:") || code.contains("UserDefaults(suiteName:")
                    // Opening a group is allowed only with a name taken from PetStore.groupID, never a literal.
                    let viaLookup = text.contains("PetStore.groupID") && !code.contains("Identifier: \"")
                        && !code.contains("suiteName: \"")
                    if path == "Shared/PetStore.swift" && (readsKey || opensGroup) { continue }
                    if readsKey || code.contains("group.") && code.contains(".amikawatch\"") { offenders.append("\(path):\(n + 1)") }
                    if opensGroup && !viaLookup { offenders.append("\(path):\(n + 1)") }
                }
            }
        }
        #expect(offenders.isEmpty, "these read the App Group without PetStore.groupID: \(offenders)")
        let store = try String(contentsOf: repo.appendingPathComponent("Shared/PetStore.swift"), encoding: .utf8)
        #expect(store.contains("static let groupID: String? = AppGroupResolver.group("))
    }
}
