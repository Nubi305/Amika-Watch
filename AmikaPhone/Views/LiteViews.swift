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
    /// -AmikaVoiceCheck (UI test, phone-ship): what a made-up test line gave from the voice in the app, no Bridge.
    @State private var voiceCheck: String?
    private var voice: LiteVoice { .shared }

    var body: some View {
        Section {
            Text(model.liteAvailability.message).font(.footnote).fixedSize(horizontal: false, vertical: true)
            if PhoneOnlyWording.showsLiteMacRows(macPaired: model.macPaired) {
                LabeledContent("Persona", value: model.persona.source == "openamika" ? "OpenAmika" : "Neutral")
            }
            LabeledContent("Now", value: model.showsLite ? "Lite" : "Full")
            if PhoneOnlyWording.showsLiteMacRows(macPaired: model.macPaired) {
                LabeledContent("Lite turns queued", value: "\(model.liteHistory.pending.count)")
            }
            // The Kokoro voice and the barge-in VAD (LiteVoice): ~96 MB, in the app (phone-ship). A stock voice, not hers:
            // it is never called her voice (docs/briefs/own-voice.md).
            LabeledContent(LiteText.voiceRow, value: voice.status)
                .accessibilityIdentifier("liteVoiceStatus")
            if let heard = voice.lastHeard {
                LabeledContent("Last reply here", value: LiteText.heard(heard))
                    .accessibilityIdentifier("liteVoiceHeard")
            }
            if voice.guardState.disabled {
                Button("Use the Kokoro voice again") { voice.reenable() }
            } else if !voice.voiceReady || !voice.vadReady {
                // Only a build without the bundled voice gets here (phone-ship): the pinned files, no Mac needed.
                Button(voice.downloading ? "Downloading..." : "Download the Kokoro voice") {
                    Task { await voice.download(bridge: try? model.client()) }
                }
                .disabled(voice.downloading)
                .accessibilityIdentifier("liteVoiceDownload")
            }
            if ProcessInfo.processInfo.arguments.contains("-AmikaVoiceCheck") {
                Button("Say a test line") {
                    voiceCheck = "Speaking..."
                    Task {
                        let spoken = await voice.speak("Hello. This is a test of the voice in the app.")
                        voiceCheck = spoken.map { String(format: "Spoke %.1f s", Double($0.audio.count) / Double(AudioFormat.replyBytesPerSecond)) }
                            ?? "No sound"
                    }
                }
                .accessibilityIdentifier("liteVoiceCheck")
                if let voiceCheck {
                    Text(voiceCheck).accessibilityIdentifier("liteVoiceCheckResult")
                }
            }
            Toggle("Stop her when I talk", isOn: Bindable(voice).bargeIn)
                .accessibilityIdentifier("liteBargeIn")
            Button("Delete Lite Data", role: .destructive) { confirmDelete = true }
                .confirmationDialog("Delete what Lite Amika keeps on this iPhone?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete Lite Data", role: .destructive) { model.wipeLite() }
                    Button("Cancel", role: .cancel) {}
                }
        } header: {
            Text("Lite Amika").foregroundStyle(.amikaText)
        } footer: {
            Text("\(model.macPaired ? "When your Mac is asleep, a short on-device Amika answers on this iPhone. No memory, no tools. What you said goes to your Mac's chat history when it is back." : "Until her full mind is ready, a short on-device Amika answers on this iPhone. No memory, no tools.") Every lite reply is labelled \"lite\". \(LiteText.voiceFooter) With Stop her when I talk on, while she speaks this iPhone's mic listens only for when you start talking. It is off at first: her own voice can still stop her in a quiet room.").foregroundStyle(.amikaText)
        }
    }
}
