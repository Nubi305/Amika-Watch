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
    public static let passphraseNote = "There is no way to open the file without this passphrase. Keep it somewhere safe."
    public static let fileName = "Amika memory"
    public static let fileExtension = "amikamemory"
    public static let replaceTitle = "Replace what she knows now?"
    public static let replaceButton = "Replace"

    /// Setup's "Bring her memory from a file" row shows only while her memory here is empty: a fresh install. Once she
    /// knows anything, bringing a file back is Settings > Privacy's (it replaces, after his OK).
    public static func showsInSetup(turns: Int, facts: Int) -> Bool { turns == 0 && facts == 0 }

    /// Why the Export button is off, or nil when the two passphrases can seal a file.
    public static func problem(passphrase: String, again: String) -> String? {
        if passphrase.count < MemoryExport.minimumPassphrase { return MemoryExport.Failure.shortPassphrase.description }
        if passphrase != again { return "The two passphrases are not the same." }
        return nil
    }

    public static func exported() -> String { "Saved. Delete All on this iPhone doesn't delete that file: it's yours." }

    public static func imported(turns: Int, facts: Int) -> String {
        "She remembers again: \(facts) \(facts == 1 ? "thing" : "things") about you, \(turns) "
            + "\(turns == 1 ? "conversation" : "conversations")."
    }

    /// The replace question's words: what is here now, and that it goes for good.
    public static func replaceMessage(facts: Int, turns: Int) -> String {
        MemoryExport.Failure.notEmpty(facts: facts, turns: turns).description
            + " Replacing deletes them for good. To keep them, export her memory first."
    }

    /// The line for any other failure: MemoryExport's own words, or a plain one.
    public static func failed(_ error: Error) -> String {
        if let failure = error as? MemoryExport.Failure { return failure.description }
        return "Her memory couldn't be reached just now. Unlock your iPhone and try again."
    }
}
