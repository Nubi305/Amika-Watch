// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// amika://crisis (ways-in, reviewer round 38-3a): the crisis card on screen at once, by itself. A flagged Ask or Tell
// says the numbers and sets this card for the next time the app opens; it does not wait for her line in Chat or for a
// scroll to it. The card is the one Chat shows (Shared/CrisisCardView.swift), unchanged.
// Round 43-3: it is shown in its own window above the app's (CrisisCardWindow), so a sheet already open, an alert or
// first run never keeps it waiting; Done closes that window and what was under it is as it was.
import SwiftUI
import AmikaCore

struct CrisisLinkSheet: View {
    let card: CrisisCard
    let done: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                CrisisCardView(card: card).padding()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: done).accessibilityIdentifier("crisisLinkDone")
                }
            }
        }
        .accessibilityIdentifier("crisisLinkSheet")
    }
}
