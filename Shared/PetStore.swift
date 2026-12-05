// Where the apps leave Amika Pet's snapshot for their WidgetKit extensions (complication, iPhone widgets).
//
// Decision (brief must 4): an App Group, `group.<AMIKA_BUNDLE_PREFIX>.amikawatch`. Apple's capability tables list App
// Groups as available to the free "Apple Developer" membership on iOS and on watchOS
// (developer.apple.com/help/account/reference/supported-capabilities-ios and -watchos, read 2026-12-02).
// Without the Info.plist key the app writes to its own UserDefaults. With the key but no provisioned group,
// UserDefaults(suiteName:) still returns a store the extension cannot see (review 9). Either way the app still works
// and the complication shows Amika and "no digest yet", never wrong counts.
import Foundation
import Observation
import SwiftUI
import WidgetKit
import AmikaCore

enum PetStore {
    /// The group as this bundle was signed with it. Built as Info.plist `AmikaAppGroup` (= group.$(AMIKA_BUNDLE_PREFIX)
    /// .amikawatch, so the prefix is set in one place); WatchBridge's free-account signing renames it to
    /// group.<bundle id>.<TEAM ID>, so AmikaCore AppGroupResolver reads the bundle's embedded.mobileprovision and picks
    /// the granted name. Every reader (snapshot, quiet hours, day, Delete All, art pack) goes through this one value.
    static let groupID: String? = AppGroupResolver.group(built: builtGroupID, bundleURL: Bundle.main.bundleURL)

    /// The name the bundle was built with, before signing (Device day compares it with `groupID`: a suffix added or not).
    static let builtGroupID: String? = Bundle.main.object(forInfoDictionaryKey: "AmikaAppGroup") as? String

    /// The group's defaults; nil only when the Info.plist key is missing (not when the group is unprovisioned).
    static var shared: UserDefaults? { groupID.flatMap { UserDefaults(suiteName: $0) } }

    static let snapshotKey = "amika.pet.snapshot"
    static let quietHoursKey = "amika.pet.quietHours"
    /// Widget kinds, for WidgetCenter reloads.
    static let complicationKind = "AmikaPetComplication"
    static let widgetKind = "AmikaPetWidget"

    static func write(_ snapshot: PetSnapshot, quietHours: QuietHours) {
        let defaults = shared ?? .standard
        defaults.set(snapshot.encoded(), forKey: snapshotKey)
        if let data = try? JSONEncoder().encode(quietHours) { defaults.set(data, forKey: quietHoursKey) }
    }

    /// Delete All (spec 20.2): forget the pet's snapshot (counts, first names) and redraw the complication and
    /// widgets without it. For the device-side wipe to call; none exists in the apps yet (review 4).
    static func clear() {
        for defaults in [shared, .standard].compactMap({ $0 }) {
            defaults.removeObject(forKey: snapshotKey)
            defaults.removeObject(forKey: quietHoursKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func read() -> (snapshot: PetSnapshot, quietHours: QuietHours)? {
        guard let defaults = shared, let snapshot = PetSnapshot.decode(defaults.data(forKey: snapshotKey)) else { return nil }
        let quiet = defaults.data(forKey: quietHoursKey).flatMap { try? JSONDecoder().decode(QuietHours.self, from: $0) }
        return (snapshot, quiet ?? QuietHours())
    }
}

/// UI tests and screenshots: `-AmikaPetState sleeping` pins the pet to one state; `-AmikaPetCycle` starts at the first
/// state and shows a "Next pet state" button (identifier `petNext`), so one launch screenshots every state.
@MainActor
enum PetDebug {
    static var forcedState: PetState? {
        #if DEBUG
        if cycling { return PetState.allCases[PetCycle.shared.index % PetState.allCases.count] }
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-AmikaPetState"), i + 1 < args.count else { return nil }
        return PetState(rawValue: args[i + 1])
        #else
        return nil  // Release builds ignore the screenshot arguments (review 14).
        #endif
    }

    #if DEBUG
    static let cycling = ProcessInfo.processInfo.arguments.contains("-AmikaPetCycle")
    #else
    static let cycling = false
    #endif
}

@MainActor
@Observable
final class PetCycle {
    static let shared = PetCycle()
    var index = 0
}

/// Shown only with `-AmikaPetCycle`: steps the pinned pet state for the screenshot tests.
struct PetCycleButton: View {
    var body: some View {
        if PetDebug.cycling {
            Button("Next pet state") { PetCycle.shared.index += 1 }
                .accessibilityIdentifier("petNext")
        }
    }
}
