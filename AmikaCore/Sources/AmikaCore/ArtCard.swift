import Foundation

// No art pack? (docs/briefs/alive-phone.md, step 5.) Home shows a gentle card once: "Bring her to life: import her
// art", with the steps. It goes for good when they dismiss it or when a pack is kept, and it never shows in a care
// episode (R-2200: nothing new on screen but her calm). Everything else on Home works with the drawn body without it.
public enum ArtCard {
    public static let title = "Bring her to life: import her art"
    public static let message = "She is drawn for now. Her art pack gives her the full look she was made with."
    /// The steps, in order (the card numbers them).
    public static let steps = [
        "Save her art pack (a .zip file) in Files.",
        "Tap Import Her Art here, or in Settings.",
        "Pick the zip. She changes as soon as it is in.",
    ]
    public static let importTitle = "Import Her Art"
    public static let dismissTitle = "Not Now"
    /// UserDefaults: the card was dismissed or a pack was kept (it shows once).
    public static let doneKey = "amika.artCard.done"

    /// Whether Home shows the card now.
    public static func shows(packKept: Bool, done: Bool, care: Bool) -> Bool {
        !packKept && !done && !care
    }

    /// Whether the card is done for good: dismissed, or a pack is kept (removing it later does not bring it back).
    public static func done(dismissed: Bool, packKept: Bool, wasDone: Bool) -> Bool {
        wasDone || dismissed || packKept
    }
}
