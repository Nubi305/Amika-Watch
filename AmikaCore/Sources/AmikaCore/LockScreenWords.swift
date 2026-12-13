import Foundation

/// "Keep her words off the locked screen": one switch for every notification and complication that could show her or
/// their words (the lead's ruling for needs-you and speaks-first). Its one key lives here; speaks-first's own
/// `LockScreenWords` members (hiddenBody, body) join it as an extension when that branch merges the lead.
public enum LockScreenWords {
    public static let keepOffKey = "amika.keepWordsOffLockScreen"
}
