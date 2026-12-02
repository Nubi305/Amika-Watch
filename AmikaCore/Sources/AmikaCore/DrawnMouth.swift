import Foundation

/// The drawn face's open mouth, in the face's 100-unit space (Shared/AmikaFace.swift draws it): the vowel sets its
/// width, her voice's loudness its height, centred on (50, 75). It is here, not in the view, so it is compiled and
/// tested without Xcode: the view mixed CGFloat and Double in one CGRect, which Xcode 26.3 refused ("ambiguous use of
/// operator '-'", CI run 46975936511).
public enum DrawnMouth {
    /// The least the open mouth shows, so a quiet syllable is still a mouth.
    public static let leastOpen = 0.15

    /// Width of the open mouth: wide for "i" and "e", narrow for "u" and "o", 9 with no vowel (the PetFrame flap).
    public static func openWidth(_ vowel: AliveMouth?) -> Double {
        switch vowel {
        case .i?: 12
        case .e?: 11
        case .u?: 5.5
        case .o?: 7
        default: 9
        }
    }

    /// The ellipse to fill. `openness` is 0...1 (PetFrame.mouthOpen); below `leastOpen` it is drawn at `leastOpen`.
    public static func openRect(vowel: AliveMouth?, openness: Double) -> CGRect {
        let open = max(leastOpen, openness)
        let width = openWidth(vowel)
        return CGRect(x: 50 - width / 2, y: 75 - 4 * open, width: width, height: 8 * open)
    }
}
