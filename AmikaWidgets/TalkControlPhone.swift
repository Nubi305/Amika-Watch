// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// iOS 18+ control: "Talk to Amika" from Control Center, the Lock Screen and the Action Button (Apple's controls
// article: "Perform your app's actions from Control Center, the Lock Screen, and the Action button."). It runs
// PhoneTalkIntent (AmikaPhone/Intents/PhoneTalkIntent.swift, an OpenIntent compiled into the app and this extension),
// which opens the app on a listening turn. NOT MEASURED: placement and the Talk it starts on a real iPhone
// (docs/LAB.md, ways-in).
import AppIntents
import SwiftUI
import WidgetKit

struct TalkControlPhone: ControlWidget {
    static let kind = "amika.phone.talk-control"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: PhoneTalkIntent()) {
                Label("Talk to Amika", systemImage: "mic.fill")
            }
        }
        .displayName("Talk to Amika")
        .description("Opens Amika and starts listening.")
    }
}
