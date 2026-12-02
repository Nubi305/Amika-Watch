// Amika on the Mac's stage: the drawn face shared with the Watch and the iPhone (Shared/AmikaFace.swift), with her
// mouth following the loudness of her voice while she talks.
import SwiftUI
import AmikaCore

struct MacFace: View {
    let state: PetState
    /// 0...1 from the player's meter while she talks.
    var mouth: Double = 0
    var size: CGFloat = 200

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || state == .sleeping)) { context in
            AmikaDrawing(state: state, frame: frame(at: context.date.timeIntervalSinceReferenceDate))
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(state.spokenLabel)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("amikaFace")
    }

    private func frame(at time: TimeInterval) -> PetFrame {
        var frame = PetFrame.at(reduceMotion ? 0 : time, state: state, reduceMotion: reduceMotion)
        // Reduce Motion keeps her mouth still; otherwise it follows her voice instead of the fixed flap.
        if state == .talking, !reduceMotion { frame.mouthOpen = max(0.15, mouth) }
        return frame
    }
}
