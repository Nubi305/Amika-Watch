// Lite Amika on the iPhone screens (docs/LITE.md). Compiled and judged by the macOS CI (docs/DECISIONS.md D-07).
import SwiftUI
import AmikaCore

/// The "lite" label on every Lite Amika line. Words, not color alone (spec 16.9).
struct LiteBadge: View {
    /// .lite: "lite" (the iPhone stepped in for the Mac); .phone: "on iPhone" (Auto or his setting chose it).
    var mode: ReplyMode = .lite

    var body: some View {
        Text(mode == .phone ? mode.label : LiteText.badge)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .overlay(Capsule().stroke(.primary))
            .accessibilityLabel(mode == .phone ? mode.spokenLabel : LiteText.accessibilityBadge)
            .accessibilityIdentifier(mode == .phone ? "phoneBadge" : "liteBadge")
    }
}

/// Settings > Lite Amika: whether this iPhone can run it, which persona it would use, what waits for the Bridge.
struct LiteSettingsSection: View {
    let model: PhoneModel
    @State private var confirmDelete = false
    private var voice: LiteVoice { .shared }

    var body: some View {
        Section {
            Text(model.liteAvailability.message).font(.footnote).fixedSize(horizontal: false, vertical: true)
            LabeledContent("Persona", value: model.persona.source == "openamika" ? "OpenAmika" : "Neutral")
            LabeledContent("Now", value: model.showsLite ? "Lite" : "Full")
            LabeledContent("Lite turns queued", value: "\(model.liteHistory.pending.count)")
            // Her Kokoro voice and the barge-in VAD (LiteVoice): ~96 MB from your PC, once.
            LabeledContent("Her voice", value: voice.status)
                .accessibilityIdentifier("liteVoiceStatus")
            if voice.guardState.disabled {
                Button("Use her voice again") { voice.reenable() }
            } else if !voice.voiceReady || !voice.vadReady {
                Button(voice.downloading ? "Downloading..." : "Download her voice from your Mac") {
                    Task { if let client = try? model.client() { await voice.download(from: client) } }
                }
                .disabled(voice.downloading)
                .accessibilityIdentifier("liteVoiceDownload")
            }
            Toggle("Stop her when I talk", isOn: Bindable(voice).bargeIn)
                .accessibilityIdentifier("liteBargeIn")
            Button("Delete Lite Data", role: .destructive) { confirmDelete = true }
                .confirmationDialog("Delete what Lite Amika keeps on this iPhone?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete Lite Data", role: .destructive) { model.wipeLite() }
                    Button("Cancel", role: .cancel) {}
                }
        } header: {
            Text("Lite Amika")
        } footer: {
            Text("When your Mac is asleep, a short on-device Amika answers on this iPhone. No memory, no tools. What you said goes to your Mac's chat history when it is back. Every lite reply is labelled \"lite\". With her voice downloaded she speaks in it (Kokoro, on this iPhone); while she speaks, this iPhone's mic listens only for when you start talking.")
        }
    }
}
