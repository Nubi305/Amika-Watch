import Foundation

// Which App Group the apps share, as the signing actually granted it (phone-ship round 4, D-402: free Apple ID,
// WatchBridge). The build names the group `group.<AMIKA_BUNDLE_PREFIX>.amikawatch` (Info.plist `AmikaAppGroup`,
// the entitlements files). WatchBridge 0.1.8 does not keep the app's own entitlements: it signs each bundle with its
// team profile's entitlements, and the one group it registers is `group.<main bundle id>.<TEAM ID>` (its vendored
// isideload, sideload/sign.rs and sideloader.rs at tag v0.1.8, read 2026-12-05). The name the app was built with then
// has no container, and the widgets and complication would not see the app's snapshot. Each signed bundle carries its
// profile (embedded.mobileprovision: a CMS envelope around an XML plist); its Entitlements say which groups were
// granted. The same rule, run in the app and in each extension, picks the same group in all of them.
// Not measured on a device: which group WatchBridge's profile holds on iOS 27.

public enum AppGroupResolver {
    /// The group to use: the built one when the profile grants it (Xcode, a paid team, or no profile to read); else the
    /// granted group that is the built one plus a suffix (WatchBridge's `.<TEAM ID>`); else the only granted group; else
    /// the built one (the app then falls back to its own storage, as it does today).
    public static func resolve(built: String?, granted: [String]) -> String? {
        guard let built else { return granted.count == 1 ? granted[0] : nil }
        if granted.isEmpty || granted.contains(built) { return built }
        let suffixed = granted.filter { $0.hasPrefix(built + ".") }.sorted()
        if let first = suffixed.first { return first }
        return granted.count == 1 ? granted[0] : built
    }

    /// The application groups an embedded.mobileprovision grants, or [] when it is not there or not readable. The
    /// profile is signed (CMS); its payload is a plain XML plist, read here without checking the signature (iOS
    /// checked it at install; this only reads which names were granted).
    public static func grantedGroups(profile data: Data?) -> [String] {
        guard let data,
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex) else { return [] }
        let plist = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let root = try? PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any],
              let entitlements = root["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String] else { return [] }
        return groups
    }

    /// The bundle's own profile (App Store builds have none: then the built name is used).
    public static func grantedGroups(bundleURL: URL) -> [String] {
        grantedGroups(profile: try? Data(contentsOf: bundleURL.appendingPathComponent("embedded.mobileprovision")))
    }

    /// The one entry every target uses (Shared/PetStore.swift `groupID`: the iPhone app, its widgets, the Watch app, its
    /// complication, the Mac): the name the bundle was built with (Info.plist `AmikaAppGroup`) resolved against the
    /// groups its own signed profile grants. Each extension reads its own appex's profile; a Mac app has
    /// Contents/embedded.provisionprofile, not this file, so it keeps the built name.
    public static func group(built: String?, bundleURL: URL) -> String? {
        resolve(built: built, granted: grantedGroups(bundleURL: bundleURL))
    }
}
