import Testing
@testable import AmikaCore

/// The crisis screen's text/ground pairs (CrisisUITests, D-76), pinned by name in the palette proof, in every palette
/// (light and dark): her reply in the accent-wash bubble, the user's bubble, the card's lines and note on its surface,
/// and the card's call/text/chat rows on the accent wash over the surface (Shared/CrisisCardView.swift).
struct CrisisContrastTests {
    static let crisisPairs = [
        "text on accent wash over background",      // her reply "I'm glad you told me. I'm here with you."
        "textSecondary on accent wash over background",  // her bubble's time
        "text on surface",                          // the user's bubble, the card's title and lines
        "textSecondary on surface",                 // the card's country note
        "text on accent wash over surface",         // a row's title: "Call 988", "Text 988", "Chat online"
        "textSecondary on accent wash over surface",  // a row's detail: "988 Suicide & Crisis Lifeline"
    ]

    @Test(arguments: AmikaPalette.all.map(\.name))
    func everyCrisisPairPassesAA(_ name: String) {
        let palette = AmikaPalette.all.first { $0.name == name }!.palette
        let pairs = Dictionary(palette.contrastPairs.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        for wanted in Self.crisisPairs {
            guard let pair = pairs[wanted] else {
                Issue.record("\(name): the proof has no pair '\(wanted)'")
                continue
            }
            let ratio = Contrast.ratio(pair.text, pair.background)
            print("CRISIS-CONTRAST \(name): \(wanted) \(pair.text.hex) on \(pair.background.hex) = \(String(format: "%.2f", ratio))")
            #expect(ratio >= 4.5, "\(name): \(wanted) = \(ratio)")
        }
    }
}
