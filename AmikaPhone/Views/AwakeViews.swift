// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// docs/briefs/awake-2.md: Settings for what she does with the app closed, shown on the Place reminders screen. Step 2:
// the one switch for wakes when they move (off by default, R-016), with what it is for in one sentence, what is kept,
// and, when iOS has not allowed it, what to do.
import SwiftUI
import AmikaCore

struct AwakeSections: View {
    @State private var on = PhoneMoveWakes.shared.on
    @State private var status = PhoneMoveWakes.shared.status
    @State private var asking = false

    var body: some View {
        Section {
            Toggle(MoveWakes.title, isOn: Binding(get: { on }, set: { value in
                on = value
                asking = true
                Task {
                    await PhoneMoveWakes.shared.set(value)
                    status = PhoneMoveWakes.shared.status
                    asking = false
                }
            }))
            .disabled(asking)
            .accessibilityIdentifier("awake.moveWakes")
            if let status {
                Text(status)
                    .font(.footnote)
                    .foregroundStyle(.amikaText)
                    .accessibilityIdentifier("awake.moveWakes.status")
            }
        } header: {
            Text("With the app closed")
                .foregroundStyle(.amikaText)
        } footer: {
            Text(MoveWakes.purpose + " " + MoveWakes.keeps)
                .foregroundStyle(.amikaText)
        }
    }
}
