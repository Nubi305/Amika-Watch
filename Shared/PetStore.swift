// Where the apps leave Amika Pet's snapshot for their WidgetKit extensions (complication, iPhone widgets).
//
// Decision (brief must 4): an App Group, `group.<AMIKA_BUNDLE_PREFIX>.amikawatch`. Apple's capability tables list App
// Groups as available to the free "Apple Developer" membership on iOS and on watchOS
// (developer.apple.com/help/account/reference/supported-capabilities-ios and -watchos, read 2026-12-02).
// If the group container is not there (entitlement missing or not provisioned), the app falls back to its own
// UserDefaults: the app still works, and the complication shows Amika without counts instead of wrong counts.
import Foundation
import Observation
import SwiftUI
import AmikaCore

enum PetStore {
    /// From Info.plist `AmikaAppGroup` (= group.$(AMIKA_BUNDLE_PREFIX).amikawatch), so the prefix is set in one place.
    static var groupID: String? { Bundle.main.object(forInfoDictionaryKey: "AmikaAppGroup") as? String }

    /// The shared defaults, or nil when the group is not available.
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
        if cycling { return PetState.allCases[PetCycle.shared.index % PetState.allCases.count] }
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-AmikaPetState"), i + 1 < args.count else { return nil }
        return PetState(rawValue: args[i + 1])
    }

    static let cycling = ProcessInfo.processInfo.arguments.contains("-AmikaPetCycle")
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
