// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// ways-in step 2 (docs/briefs/ways-in.md): one tap from the wrist. A watchOS 26 control for Control Center, the Smart
// Stack and (where the system offers controls for it) the Action button: it runs StartErrandIntent (TalkIntent.swift,
// an OpenIntent in the app and this extension), which opens Amika on the Errand screen listening, through the App
// Group mailbox (AmikaCore ErrandRequestMailbox). NOT MEASURED: placement and the start, on a real Watch (docs/LAB.md).
import AppIntents
import SwiftUI
import WidgetKit

struct ErrandControl: ControlWidget {
    static let kind = "amika.errand-control"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: StartErrandIntent()) {
                Label("Amika Errand", systemImage: "checklist.checked")
            }
        }
        .displayName("Amika Errand")
        .description("Opens Amika and listens for one thing to do.")
    }
}
