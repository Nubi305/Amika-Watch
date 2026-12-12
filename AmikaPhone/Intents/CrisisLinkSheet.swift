// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// amika://crisis (ways-in, reviewer round 38-3a): the crisis card on screen at once, by itself. A flagged Ask or Tell
// says the numbers and sets this card for the next time the app opens; it does not wait for her line in Chat or for a
// scroll to it. The card is the one Chat shows (Shared/CrisisCardView.swift), unchanged.
import SwiftUI
import AmikaCore

struct CrisisLinkSheet: View {
    let card: CrisisCard
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                CrisisCardView(card: card).padding()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("crisisLinkDone")
                }
            }
        }
        .accessibilityIdentifier("crisisLinkSheet")
    }
}
