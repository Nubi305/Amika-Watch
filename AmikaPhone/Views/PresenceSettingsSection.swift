// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// Presence (docs/PRESENCE.md): the switch, on by default, with a line that says what it is, and what this iPhone
// keeps from the PC.
import SwiftUI
import AmikaCore

struct PresenceSettingsSection: View {
    @Bindable var model: PhoneModel
    private let presence = PhonePresence.shared

    var body: some View {
        Section {
            Toggle("While she thinks", isOn: $model.settings.presence)
                .accessibilityIdentifier("presenceToggle")
        } footer: {
            Text(AmikaSettings.presenceExplanation + " " + keptLine).foregroundStyle(.amikaText)
        }
    }

    private var keptLine: String {
        let n = presence.clips.count
        if n == 0 { return "No sounds from your Mac yet." }
        let own = presence.clips.allSatisfy { $0.voice == .own }
        return "\(n) sound\(n == 1 ? "" : "s") from your Mac" + (own ? ", in her own voice." : ".")
    }
}
