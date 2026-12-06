// "Keep her memory" on the iPhone (Settings > Privacy, and one row in Setup): the words the screens say and the
// passphrase rules, here so they are tested on Linux. The file itself: MemoryExport.swift.
import Foundation

public enum KeepMemoryWords {
    public static let exportTitle = "Export her memory…"
    public static let importTitle = "Bring her memory from a file…"
    public static let setupTitle = "Bring her memory from a file"
    public static let sectionFooter = "Keeps what she knows of you in one file, locked with a passphrase you choose: "
        + "for a new iPhone, or when the app has to be installed again. The file stays wherever you put it."
    public static let setupDetail = "Installed Amika again? Bring back what she knew from a file you exported."
    /// The import screen's line (lead, after round 20): a file is her memory as it was at its export, whole, so
    /// what he had her forget since then comes back with it.
    public static let olderFile = "A file brings back what she knew when it was exported. Anything you've asked her "
        + "to forget on this iPhone stays forgotten, except things she learned before an update let her forget for real."
    public static let passphraseNote = "There is no way to open the file without this passphrase. Keep it somewhere "
        + "safe: if iOS offers to save it in your passwords, saving it there is a good way."
    public static let sealing = "Locking her memory with your passphrase…"
    public static let opening = "Opening the file with your passphrase…"
    public static let replacing = "Bringing her memory back…"
    public static let unreadable = "That file couldn't be read. Nothing was imported."
    public static let deleteAllRunning = "Delete All is running. Bring her memory back once it has finished."
    public static let cancel = "Cancel"
    /// Her line for a turn that waited while her memory was being replaced from a file (her mind dropped it unread).
    public static let turnDuringImport = "I was just bringing my memory back from your file and missed that. Could you say it again?"
    public static let fileName = "Amika memory"
    public static let fileExtension = "amikamemory"
    public static let replaceTitle = "Replace what she knows now?"
    public static let replaceButton = "Replace"

    /// Setup's "Bring her memory from a file" row shows only while her memory here is empty: a fresh install. Once she
    /// knows anything, bringing a file back is Settings > Privacy's (it replaces, after their OK).
    public static func showsInSetup(turns: Int, facts: Int) -> Bool { turns == 0 && facts == 0 }

    /// The export screen's footer: the passphrase note until they have typed, then what still stops the Export button.
    public static func exportFooter(passphrase: String, again: String) -> String {
        if passphrase.isEmpty && again.isEmpty { return passphraseNote }
        return problem(passphrase: passphrase, again: again) ?? passphraseNote
    }

    /// Why the Export button is off, or nil when the two passphrases can seal a file.
    public static func problem(passphrase: String, again: String) -> String? {
        if passphrase.count < MemoryExport.minimumPassphrase { return MemoryExport.Failure.shortPassphrase.description }
        if passphrase != again { return "The two passphrases are not the same." }
        return nil
    }

    public static func exported() -> String { "Saved. Delete All on this iPhone doesn't delete that file: it's yours." }

    /// What is counted, said (fable-review-core round 20): a turn is one exchange (one thing said and its reply), not
    /// a conversation, a word the Journal uses for something else.
    public static func exchanges(_ turns: Int) -> String {
        "\(turns) \(turns == 1 ? "exchange" : "exchanges") with you (one is a thing said and its reply)"
    }

    public static func imported(turns: Int, facts: Int) -> String {
        "She remembers again: \(facts) \(facts == 1 ? "thing" : "things") about you, \(exchanges(turns))."
    }

    /// The import committed and a step after it failed: what was here is gone, so never "nothing was changed".
    public static let replacedThenFailed = "Her memory was replaced with the one in the file, but something after "
        + "that didn't finish. What she knew here before is gone."

    /// The replace question's words: what is here now, and that it goes for good.
    public static func replaceMessage(facts: Int, turns: Int) -> String {
        MemoryExport.Failure.notEmpty(facts: facts, turns: turns).description
            + " Replacing deletes them for good. To keep them, export her memory first."
    }

    /// Her memory could not be opened (before the first unlock since the phone started, her memory is shut).
    public struct MemoryShut: Error { public init() {} }

    /// The line for a failure: MemoryExport's own words; "unlock" only when her memory was shut; after the import's
    /// commit, that her memory was replaced; a full disk said as such; anything else plainly, with nothing changed
    /// (review round 15-6, phone-amika; round 20).
    public static func failed(_ error: Error) -> String {
        if let failure = error as? MemoryExport.Failure { return failure.description }
        if error is MemoryStore.ReplacedThenFailed { return replacedThenFailed }
        if error is MemoryShut { return "Her memory couldn't be reached just now. Unlock your iPhone and try again." }
        let said = String(describing: error).lowercased()
        if said.contains("full") || said.contains("space") || (error as NSError).code == NSFileWriteOutOfSpaceError {
            return "There isn't enough free space on this iPhone. Nothing was changed."
        }
        return "That didn't work, and nothing was changed. Try again."
    }
}
