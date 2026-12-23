import Foundation

// Her look on the first day (docs/briefs/first-run.md). A fresh install shows a soft glow (HerLook.placeholder); her
// look comes only from what the person keeps privately (D-009: never in git, CI or the app bundle). Setup offers her
// art pack once, after the greeting, through the same ArtPackImport path as Settings, with every one of its checks;
// afterwards Home's "Bring her look in" (docs/briefs/one-look.md) does. Nothing here names or describes the private
// art: the words say where it comes from and what to do, never what it looks like.

extension HerLookText {
    public static let title = "Her look"

    /// The setup step, one short paragraph each (each stays readable at the largest text size).
    public static let paragraphs = [
        "Until you add her look, a soft glow stands in her place.",
        "Her look comes from her art pack: a .zip file you keep privately. It is never part of the app.",
        "Pick it in Files. It stays on this iPhone and goes to your Watch. No Mac or network needed.",
    ]
    public static let add = "Add her look"
    public static let later = "Later"
    /// Where the same import lives afterwards.
    public static let laterNote = "You can add it any time: Settings > Appearance > Import Her Art."
    public static let adding = "Adding her look..."
    public static let added = "Her look is here."
    /// Settings > Appearance: the section's footer.
    public static let settingsFooter =
        "Without her art a soft glow stands in her place. Import Her Art takes the .zip you keep, checks it and keeps it on this iPhone and your Watch."
}

/// What the setup step shows, from where the import stands.
public enum HerLookStep: Equatable, Sendable {
    /// The glow, Add her look and Later.
    case offer
    /// The importer is unpacking the picked zip.
    case adding
    /// The importer refused the zip: its own sentence (ArtPackImport.sentence), and the offer again.
    case refused(String)
    /// Kept: her new look on the same screen, then Continue.
    case added

    public static func of(choice: LookChoice?, importing: Bool, problem: String?) -> HerLookStep {
        if choice == .added { return .added }
        if importing { return .adding }
        if let problem { return .refused(problem) }
        return .offer
    }
}
