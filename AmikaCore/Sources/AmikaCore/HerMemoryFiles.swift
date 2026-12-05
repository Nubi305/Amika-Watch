import Foundation

// Her memory's files on the iPhone (phone-turn round 4): a Watch Talk can come while the phone is in his pocket,
// locked. iOS data protection decides whether a file can be opened then; this states the class her memory's folder
// gets and the rule the OS applies, and opens the store through a seam the tests fake (Linux has no data protection).
// The app's ProtectedFolders sets the real class (FileProtectionType) and leaves the refusing to iOS.
// Not measured: iOS itself refusing or allowing the open on his locked iPhone, and SQLite's -wal/-shm files taking
// the folder's class (MemoryStore.protect sets it on the files there at open).

/// iOS data protection classes, by what they allow.
public enum DataProtection: String, Sendable, CaseIterable {
    case complete, completeUnlessOpen, completeUntilFirstUserAuthentication, none

    /// Whether a file of this class can be opened in `lock` (Apple's Platform Security guide, data protection classes).
    public func opens(_ lock: DeviceLock) -> Bool {
        switch (self, lock) {
        case (.none, _), (_, .unlocked): return true
        case (.completeUntilFirstUserAuthentication, .lockedAfterFirstUnlock): return true
        default: return false  // complete: locked means closed; completeUnlessOpen: no new open while locked
        }
    }
}

/// Where the phone is: just started and never unlocked, locked after he unlocked it once, or unlocked.
public enum DeviceLock: Sendable, CaseIterable {
    case beforeFirstUnlock, lockedAfterFirstUnlock, unlocked
}

/// The file system's part: make a folder with a protection class (a new one only), set the class again on one that is
/// there, and open a file (refused when its class is shut).
public protocol ProtectedFolders {
    func make(_ folder: URL, protection: DataProtection) throws
    func reprotect(_ folder: URL, protection: DataProtection) throws
    func opening(_ file: URL) throws
}

public enum HerMemoryFiles {
    /// Readable once he has unlocked the phone after it started, also while it is locked (MemoryStore.fileProtection).
    public static let protection = DataProtection.completeUntilFirstUserAuthentication
    public static let fileName = "memory.sqlite3"

    /// Her MemoryStore in `folder`: the folder made with `protection` first, then the store opened. Throws when the
    /// phone has not been unlocked since it started (the caller retries on a later turn; Lite answers meanwhile).
    /// `reprotectFailed`: setting the class again on a folder that is there failed (iOS may refuse an attribute change
    /// while the phone is locked: not measured). Never fatal: the folder kept its class from when it was made, and
    /// MemoryStore sets it on her files; the store still opens, so a locked-phone Watch Talk keeps her memory.
    public static func open(folder: URL, files: ProtectedFolders, clock: @escaping () -> Double = { Date().timeIntervalSince1970 },
                            zone: TimeZone = .current, reprotectFailed: () -> Void = {}) throws -> MemoryStore {
        try files.make(folder, protection: protection)
        do { try files.reprotect(folder, protection: protection) } catch { reprotectFailed() }
        let path = folder.appendingPathComponent(fileName)
        try files.opening(path)
        return try MemoryStore(path: path, clock: clock, zone: zone)
    }
}
