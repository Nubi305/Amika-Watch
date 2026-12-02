// Lite Amika on the iPhone screens (docs/LITE.md). Compiled and judged by the macOS CI (docs/DECISIONS.md D-07).
import SwiftUI
import AmikaCore

/// The "lite" label on every Lite Amika line. Words, not color alone (spec 16.9).
struct LiteBadge: View {
    var body: some View {
        Text(LiteText.badge)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .overlay(Capsule().stroke(.primary))
            .accessibilityLabel(LiteText.accessibilityBadge)
            .accessibilityIdentifier("liteBadge")
    }
}

/// Settings > Lite Amika: whether this iPhone can run it, which persona it would use, what waits for the Bridge.
struct LiteSettingsSection: View {
    let model: PhoneModel

    var body: some View {
        Section {
            Text(model.liteAvailability.message).font(.footnote).fixedSize(horizontal: false, vertical: true)
            LabeledContent("Persona", value: model.persona.source == "openamika" ? "OpenAmika" : "Neutral")
            LabeledContent("Now", value: model.liteSwitch.mode == .lite ? "Lite" : "Full")
            LabeledContent("Lite turns queued", value: "\(model.liteHistory.pending.count)")
            Button("Delete Lite Data", role: .destructive) { model.wipeLite() }
        } header: {
            Text("Lite Amika")
        } footer: {
            Text("When your PC is asleep, a short on-device Amika answers on this iPhone. No memory, no tools, nothing sent anywhere. Every lite reply is labelled \"lite\".")
        }
    }
}
