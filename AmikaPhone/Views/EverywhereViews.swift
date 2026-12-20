// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import AmikaCore
import SwiftUI

/// everywhere: Settings > Her mind > "Where she shows up": what this build gives her surfaces (her messages, widgets,
/// the Watch face) and what the missing piece would add (AmikaCore EverywhereSetup, tested). The first-run branch's
/// "Is she working?" check reads the same lines.
struct EverywhereSettingsSection: View {
    @State private var lines: [String] = []

    var body: some View {
        Section {
            ForEach(lines, id: \.self) { line in
                Text(line).foregroundStyle(.amikaText)
            }
        } header: {
            Text("Where she shows up")
        }
        .accessibilityIdentifier("everywhereSection")
        .task {
            lines = EverywhereSetup.lines(appGroupShared: EverywhereSetup.appGroupShared(PhoneDeviceDay.appGroup()),
                                          communicationEntitled: PhoneHerMessages.entitled)
        }
    }
}
