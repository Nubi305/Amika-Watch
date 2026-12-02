// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// watchOS 26 control: "Talk to Amika" from Control Center, the Smart Stack and (where the system offers controls for it)
// the Action button. It runs TalkToAmikaIntent (AmikaWatch/Interaction/TalkIntent.swift), which opens the app and
// starts a turn. NOT MEASURED: placement in Control Center, the Smart Stack or on the Action button on a real Watch.
import AppIntents
import SwiftUI
import WidgetKit

struct TalkControl: ControlWidget {
    static let kind = "amika.talk-control"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: TalkToAmikaIntent()) {
                Label("Talk to Amika", systemImage: "mic.fill")
            }
        }
        .displayName("Talk to Amika")
        .description("Opens Amika and starts listening.")
    }
}
