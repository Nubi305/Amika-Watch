// Voice at :00 (D-26, docs/VOICE.md): the Watch screen. Written on Linux; compiled and audited by the macOS CI.
import SwiftUI
import AmikaCore

/// Settings > Amika at :00: Start / Stop Companion Mode (watchOS starts the workout session from the app in front),
/// what each route will do, and what it costs. The switches themselves are on the iPhone (Settings > Amika at :00).
struct VoiceAtHourWatchView: View {
    let companion: CompanionMode
    let chain: SmartAlarmChain

    var body: some View {
        List {
            Section {
                Text(companion.state.statusText)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("companionStatus")
                if companion.isRunning {
                    // A plain button (store-ready step 4, HIG 12): it ends the session and Start begins it again;
                    // nothing is deleted, so it is not destructive.
                    Button("Stop Companion Mode") { companion.stopTapped() }
                        .accessibilityIdentifier("companionStopButton")
                } else if companion.canStart {
                    Button("Start Companion Mode") { Task { await companion.start() } }
                        .accessibilityIdentifier("companionStartButton")
                }
            } header: {
                Text("Companion Mode")
            } footer: {
                Text("Runs a Mind & Body workout session so she can speak every hour on the Watch speaker. While it runs, the Watch shows a workout in progress (Mind & Body) and your Activity rings move as during any workout (DTS; how much: not measured). Battery: not measured yet (Lab). Amika saves no workout to Health or the Workout app history; what the Watch itself records during the session (heart rate, active energy) is not measured. Ends at bedtime, on the charger, in Low Power Mode or below your battery floor.")
                    .font(.footnote)
            }
            // D-55: not in this build (one extended-runtime type per app; the breathing minute keeps it): not shown.
            if SmartAlarmChain.inThisBuild {
                Section {
                    Text(smartAlarmLine)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("smartAlarmStatus")
                } header: {
                    Text("Smart alarm (experiment)")
                } footer: {
                    Text("Arms the next hour each time you open Amika (watchOS arms it only from the app in front). Shows the system alarm screen at :00.")
                        .font(.footnote)
                }
            }
            if let next = companion.nextRoute {
                Section("Next hour") {
                    Text(next.route.title).font(.footnote).accessibilityIdentifier("nextVoiceRoute")
                    if !next.reason.isEmpty {
                        Text(next.reason).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Amika at :00")
    }

    private var smartAlarmLine: String {
        guard SmartAlarmChain.inThisBuild else { return SmartAlarmChain.notInThisBuild }
        if let hour = chain.armedFor {
            return "Armed for \(hour.formatted(date: .omitted, time: .shortened))."
        }
        return chain.chain.armFailures > 0 ? "Not armed: open Amika to arm the next hour." : "Not armed."
    }
}
