// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// amika://crisis (ways-in, reviewer round 38-3a): the crisis card on screen at once, by itself. A flagged Ask or Tell
// says the numbers and sets this card for the next time the app opens; it does not wait for her line in Chat or for a
// scroll to it. The card is the one Chat shows (Shared/CrisisCardView.swift), unchanged.
// Rounds 43-3 and 51-1: it is the root of a window of its own above the app's (CrisisCardCover), so a sheet already
// open, coming in or going, or first run never keeps it waiting or takes it away; Done hides that window alone.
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
