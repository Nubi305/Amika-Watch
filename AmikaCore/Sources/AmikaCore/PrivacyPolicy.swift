import Foundation

/// Settings > Privacy & Data > Privacy Policy (store-ready step 3, HIG 4): App Review wants the privacy policy reachable
/// in the app. The policy is the project's PRIVACY.md, on the public repository's default branch (`blob/HEAD` follows
/// it if that branch is renamed), opened in Safari. One text, so the app and its tests agree.
public enum PrivacyPolicy {
    public static let title = "Privacy Policy"
    /// The file at the repository's root that this link shows (PrivacyPolicyTests checks it is there).
    public static let file = "PRIVACY.md"
    public static let url = URL(string: "https://github.com/nubi305/amika-watch/blob/HEAD/\(file)")!
    public static let footer = "What Amika keeps, where, for how long, and how to delete it. Opens in Safari."
}
