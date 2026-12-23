// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// her-messages step 4 (docs/briefs/her-messages.md): "one tap pauses everything (Settings, Control Center control, the
// Watch)". The control (AmikaWidgets/HerPauseControl.swift) runs this intent, compiled into the app and the widget
// extension, so it may run outside the app: it writes the App Group's flag (HerMessages.pauseKey), which the app takes
// into her settings before she answers, sends or hands a message to the shortcut (PhoneHerMessages.syncPause), and
// which the app writes on each change made in Settings or from the Watch. NOT MEASURED: on a real iPhone.
import AmikaCore
import AppIntents
import Foundation
import WidgetKit

struct HerPauseIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Pause Her Messages"
    static let description = IntentDescription("Pauses Amika answering and sending your texts, or resumes her.")
    static let isDiscoverable = false

    @Parameter(title: "Paused")
    var value: Bool

    func perform() async throws -> some IntentResult {
        HerPauseFlag.set(value)
        return .result()
    }
}

/// The App Group's pause flag, shared by the app and its control.
enum HerPauseFlag {
    static let controlKind = "amika.phone.her-pause-control"

    /// nil: never written (an older build, or no App Group): the app's own setting stands.
    static func stored() -> Bool? { (PetStore.shared ?? .standard).object(forKey: HerMessages.pauseKey) as? Bool }

    static func set(_ paused: Bool) {
        let defaults = PetStore.shared ?? .standard
        guard defaults.object(forKey: HerMessages.pauseKey) as? Bool != paused else { return }
        defaults.set(paused, forKey: HerMessages.pauseKey)
        ControlCenter.shared.reloadControls(ofKind: controlKind)
    }

    /// Delete All: the flag goes with her settings.
    static func clear() {
        (PetStore.shared ?? .standard).removeObject(forKey: HerMessages.pauseKey)
        ControlCenter.shared.reloadControls(ofKind: controlKind)
    }
}
