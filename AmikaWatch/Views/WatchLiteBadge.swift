// Lite Amika on the Watch (docs/LITE.md). The Watch never runs the model; it only shows that the reply was lite.
import SwiftUI
import AmikaCore

/// A small "lite" capsule next to her words: the reply came from the iPhone's on-device model, not the PC.
struct WatchLiteBadge: View {
    var body: some View {
        Text(LiteText.badge)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .padding(.horizontal, 5)
            .overlay(Capsule().stroke(.secondary))
            .accessibilityLabel(LiteText.accessibilityBadge)
            .accessibilityIdentifier("liteBadge")
    }
}
