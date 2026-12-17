// Lite Amika on the Watch (docs/LITE.md). The Watch never runs the model; it only shows that the reply was lite.
import SwiftUI
import AmikaCore

/// A small "lite" capsule next to her words: the reply came from the iPhone's on-device model, not the PC.
struct WatchLiteBadge: View {
    /// .phone: "on iPhone", her reply made on the iPhone because Auto or his setting chose it (docs/PHONE_BRAIN.md).
    var mode: ReplyMode = .lite

    var body: some View {
        Text(mode == .phone ? mode.label : LiteText.badge)
            .amikaFont(AmikaType.chip)  // scales with text size (swiftui-pro round 1; was a fixed 11 pt)
            .padding(.horizontal, 5)
            .overlay(Capsule().stroke(.secondary))
            .accessibilityLabel(mode == .phone ? mode.spokenLabel : LiteText.accessibilityBadge)
            .accessibilityIdentifier(mode == .phone ? "phoneBadge" : "liteBadge")
    }
}
