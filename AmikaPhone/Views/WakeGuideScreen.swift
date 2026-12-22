// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
// her-morning step 3: how her morning comes with no app open (AmikaCore WakeGuide holds the words).
import AmikaCore
import SwiftUI

struct WakeGuideScreen: View {
    var body: some View {
        List {
            Section {
                Text(WakeGuide.intro).font(.body).foregroundStyle(.amikaText)
            }
            Section(amika: LocalizedStringKey(WakeGuide.hersTitle)) {
                Text(WakeGuide.hers).font(.body).foregroundStyle(.amikaText)
            }
            Section(amika: LocalizedStringKey(WakeGuide.clockTitle)) {
                ForEach(Array(WakeGuide.clockSteps.enumerated()), id: \.offset) { i, step in
                    Text("\(i + 1). \(step)").font(.body).foregroundStyle(.amikaText)
                }
                if let shortcuts = URL(string: "shortcuts://") {
                    Link("Open Shortcuts", destination: shortcuts).font(.body)
                        .accessibilityIdentifier("wakeGuideShortcuts")
                }
            }
            Section {
                ForEach(WakeGuide.nightSteps, id: \.self) { Text($0).font(.body).foregroundStyle(.amikaText) }
            } header: {
                Text(WakeGuide.nightTitle).foregroundStyle(.amikaText)
            } footer: {
                Text(WakeGuide.footer).foregroundStyle(.amikaText)
            }
        }
        .navigationTitle(WakeGuide.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
