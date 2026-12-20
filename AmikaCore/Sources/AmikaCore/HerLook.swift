import Foundation

// Her look on the first day (docs/briefs/first-run.md). A fresh install shows the stand-in drawing built into the app;
// her real look comes only from the art pack the person keeps privately (D-009: never in git, CI or the app bundle).
// Setup offers it once, after the greeting, and Home keeps a card for it while the stand-in shows. Both open the
// Files picker and run the same ArtPackImport path as Settings, with every one of its checks. Nothing here names or
// describes the private art: the words say where it comes from and what to do, never what it looks like.

public enum HerLookText {
    public static let title = "Her look"

    /// The setup step, one short paragraph each (each stays readable at the largest text size).
    public static let paragraphs = [
        "This is the stand-in look, built into the app.",
        "Her real look comes from her art pack: a .zip file you keep privately. It is never part of the app.",
        "Pick it in Files. It stays on this iPhone and goes to your Watch. No Mac or network needed.",
    ]
    public static let add = "Add her look"
    public static let later = "Later"
    /// Where the same import lives afterwards.
    public static let laterNote = "You can add it any time: Settings > Appearance > Import Her Art."
    public static let adding = "Adding her look..."
    public static let added = "Her look is here."
    /// Home's card while the stand-in shows.
    public static let homeCard = "This is the stand-in look."
    public static let homeCardDetail = "Her real look comes from the art pack you keep."
    public static let dismiss = "Don't show again"
    /// Settings > Appearance: the section's footer.
    public static let settingsFooter =
        "Without an art pack Amika shows the stand-in look. Import Her Art takes the .zip you keep, checks it and keeps it on this iPhone and your Watch."
}

/// Home's card: "This is the stand-in look. Add her look". Shown while no pack is kept, first run is not on screen,
/// and it was not dismissed for good. A kept pack takes it away; removing the pack later brings it back unless it was
/// dismissed. Delete All forgets the dismissal with every other key (it is not in DeleteAll.keptKeys).
public enum HerLookCard {
    public static let dismissedKey = "amika.herLook.cardDismissed"

    public static func shows(packKept: Bool, dismissed: Bool, firstRunOnScreen: Bool) -> Bool {
        !packKept && !dismissed && !firstRunOnScreen
    }
}

/// What the setup step shows, from where the import stands.
public enum HerLookStep: Equatable, Sendable {
    /// The stand-in, Add her look and Later.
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
