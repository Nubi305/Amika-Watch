// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// her-messages step 4: "Pause Her Messages" in Control Center and on the Lock Screen, one tap. It runs HerPauseIntent
// (AmikaPhone/Intents/HerPauseIntent.swift, compiled into the app and this extension), which writes the App Group's
// flag the app reads before she answers or sends. NOT MEASURED: placement and the pause it gives on a real iPhone.
import AmikaCore
import AppIntents
import SwiftUI
import WidgetKit

struct HerPauseControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: HerPauseFlag.controlKind, provider: Provider()) { paused in
            ControlWidgetToggle("Pause Her Messages", isOn: paused, action: HerPauseIntent()) { isOn in
                Label(isOn ? "Paused" : "Answering", systemImage: isOn ? "pause.circle.fill" : "message.fill")
            }
        }
        .displayName("Pause Her Messages")
        .description("Pauses Amika answering and sending your texts, or resumes her.")
    }

    struct Provider: ControlValueProvider {
        var previewValue: Bool { false }
        func currentValue() async throws -> Bool { HerPauseFlag.stored() ?? false }
    }
}
