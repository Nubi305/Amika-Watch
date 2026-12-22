// Review fable-app item 12: his words that wait on this iPhone (the turns waiting for her brain, Chat's cache, what her
// hands booked) are kept in Application Support/Private, out of backups and completeUntilFirstUserAuthentication
// (AmikaCore PrivateFile; the folder gets both from PhoneProtectedFolders, as her memory's does). Older builds kept
// them in UserDefaults: `file(_:migrating:)` moves each once. Delete All removes the folder (DeleteAll.Store.privateFiles).
// Not measured: iOS applying the class, and the folder left out of a real iCloud or computer backup.
import Foundation
import AmikaCore

enum PhonePrivateFiles {
    static func folder() -> URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent(PrivateFiles.folderName, isDirectory: true)
    }

    static func file(_ name: String) -> PrivateFile { PrivateFile(folder: folder(), name: name) }

    /// The file's data, after moving what an older build left in UserDefaults under `key` (once).
    static func read(_ name: String, migrating key: String) -> Data? {
        file(name).migrate(from: .standard, key: key, files: PhoneProtectedFolders())
    }

    /// True when `data` is on disk.
    @discardableResult
    static func write(_ name: String, _ data: Data?) -> Bool {
        file(name).write(data, files: PhoneProtectedFolders())
    }

    /// Chat's file is written here, off main (PhoneWiring.chatChanged): the newest Chat waiting wins.
    static let chatWriter = LatestWins(label: "amika.chat.cache")

    /// Delete All: every file there (after Chat's write in progress, if any; the one waiting is dropped).
    static func deleteAll() {
        chatWriter.discardAndWait()
        try? FileManager.default.removeItem(at: folder())
    }
}
