// Always Listening on the Watch (D-007): the status line on Home and the Start / Stop / Debug screen.
// NOT COMPILED YET on Linux; judged by the macOS CI.
import SwiftUI
import AmikaCore

/// One line under Home: never says "listening" unless the mic is open for the wake phrase.
struct ListeningStatusLine: View {
    let engine: AlwaysListeningEngine

    var body: some View {
        if engine.enabled {
            Label(engine.statusText, systemImage: engine.isListening ? "ear.fill" : "ear.trianglebadge.exclamationmark")
                .font(.footnote)
                .foregroundStyle(engine.isListening ? Color.green : Color.yellow)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("listeningStatusLine")
        }
    }
}

/// Settings > Always Listening: Start (watchOS needs this tap in the foreground), Stop, the false-wake report and the
/// Debug counters. The switch itself is on the iPhone, behind the one-time consent screen.
struct AlwaysListeningWatchView: View {
    let engine: AlwaysListeningEngine
    /// store-ready step 2: the counts are a developer tool, shown only with About > Developer's switch on.
    @AppStorage(DeveloperTools.defaultsKey) private var developerTools = false

    var body: some View {
        List {
            Section {
                Text(engine.statusText)
                    .font(.headline)
                    .accessibilityIdentifier("listeningStatus")
                if engine.canStart {
                    Button("Start listening") { engine.tapStart() }
                        .accessibilityIdentifier("startListeningButton")
                }
                if engine.isListening {
                    Button("Stop listening", role: .destructive) { engine.tapStop() }
                        .accessibilityIdentifier("stopListeningButton")
                }
                if engine.canReportFalseWake {
                    Button("That wasn't me") { engine.reportFalseWake() }
                        .font(.footnote)
                }
            } footer: {
                Text(footer).font(.footnote)
            }
            if let phone = engine.phoneStatus {
                Text(phone.line).font(.footnote)
            }
            #if AMIKA_DEVELOPER_TOOLS
            if developerTools {
                Section("Debug") {
                    let c = engine.counters
                    LabeledContent("Snippets sent", value: "\(c.snippetsSent)")
                    LabeledContent("Checked", value: "\(c.snippetsChecked)")
                    LabeledContent("Wakes", value: "\(c.wakes)")
                    LabeledContent("False wakes", value: "\(c.falseWakesReported)")
                    LabeledContent("Skipped, no iPhone", value: "\(c.skippedUnreachable)")
                    LabeledContent("Skipped, rate", value: "\(c.skippedRateLimited)")
                    LabeledContent("Pauses", value: "\(c.pauses)")
                    LabeledContent("Speech gate kept", value: engine.gateSummary)
                }
            }
            #endif
        }
        .navigationTitle("Listening")
    }

    private var footer: String {
        if !engine.enabled {
            return "Turn on Always Listening in the Amika app on your iPhone."
        }
        return "Say \"\(engine.phrase)\". Your iPhone checks short clips on-device; nothing is saved. A call or Siri pauses it."
    }
}
