import Foundation

/// watch-link step 7 (the Apple-guidelines audit, HIG 6-8): the words on the Watch's main screens, in one place so the
/// Linux tests can hold the app to them (the app targets do not build on Linux, D-07).
public enum WatchScreenTitle {
    /// HIG 8: each of the five main Watch screens has a short title.
    public static let talk = "Talk"
    public static let digest = "Digest"
    public static let message = "Message"
    public static let look = "Look"
    public static let settings = "Settings"

    public static let all = [talk, digest, message, look, settings]
}

/// HIG 6: the approval card's answers are named, and one of them decides nothing.
public enum ApprovalCardWords {
    /// Was an X: a close-looking mark that denied.
    public static let deny = "Deny"
    /// Neutral: the card leaves, the approval stays waiting (Needs you lists it, and it can be opened again).
    public static let later = "Later"
    public static let laterHint = "Leaves it waiting. Find it again under Needs you."
}

/// HIG 7: a confirmation's buttons are verbs, not Yes / No.
public enum WatchSendConfirm {
    public static let send = "Send"
    public static let cancel = "Cancel"
}
