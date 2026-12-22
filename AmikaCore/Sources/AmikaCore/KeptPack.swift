import Foundation

/// What is kept of her art pack, in memory: her look's stamp is asked for at every publish of the pet (many a turn), and
/// reading and decoding pack.json there was disk work on the main thread. Whoever changes the pack sets it here in the
/// same step (ArtPackStore's `changed`: a commit, a finished switch, a delete), so there is no moment after a change
/// with the old one; the first value is read once, off the main thread (`learn`).
public final class KeptPack: @unchecked Sendable {
    public enum Record: Sendable, Equatable {
        /// What pack.json says; nil: no pack, or one that does not decode.
        case pack(ArtPackInstalled?)
        /// It is there and cannot be read now (before the first unlock): not the same as no pack.
        case unreadable
    }

    private let lock = NSLock()
    private let read: @Sendable () -> Record
    private var value: ArtPackInstalled??
    /// Counts changes, so a read that was under way when one came is dropped: what it saw is older.
    private var changes = 0
    private var _reads = 0

    /// `read`: the disk's answer. Called only by `learn` and `renew`.
    public init(read: @escaping @Sendable () -> Record) { self.read = read }

    /// Known: read or set since the app started.
    public var isKnown: Bool { lock.withLock { value != nil } }
    /// The outer nil: not known yet. Never the disk.
    public var known: ArtPackInstalled?? { lock.withLock { value } }
    /// The kept pack's version; nil with no pack, and until it is known. Never the disk: any thread, any number of times.
    public var version: String? { lock.withLock { value.flatMap { $0 }?.version } }
    /// How often the disk was read (for tests).
    public var reads: Int { lock.withLock { _reads } }

    /// The pack was changed to this (nil: deleted).
    public func set(_ pack: ArtPackInstalled?) {
        lock.withLock {
            changes += 1
            value = .some(pack)
        }
    }

    /// Another folder, or one that may have been changed without a word: not known until the next read.
    public func forget() {
        lock.withLock {
            changes += 1
            value = nil
        }
    }

    /// Reads the disk if it is not known. Off the main thread. Whether it is known now.
    @discardableResult
    public func learn() -> Bool { isKnown || renew() }

    /// Reads the disk whatever is known. Off the main thread. Whether it is known now.
    @discardableResult
    public func renew() -> Bool {
        let before = lock.withLock {
            _reads += 1
            return changes
        }
        let record = read()
        return lock.withLock {
            if changes == before, case .pack(let pack) = record { value = .some(pack) }
            return value != nil
        }
    }
}

extension ArtPackStore {
    /// What is kept now, told apart from a pack.json that is there and cannot be read.
    public func record() -> KeptPack.Record {
        let url = current.appendingPathComponent("pack.json")
        guard let data = try? Data(contentsOf: url) else {
            return FileManager.default.fileExists(atPath: url.path) ? .unreadable : .pack(nil)
        }
        return .pack(try? JSONDecoder().decode(ArtPackInstalled.self, from: data))
    }
}
