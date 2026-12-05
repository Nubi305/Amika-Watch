import Foundation

/// Her learn queue on disk (phone-turn item 15): the exchanges waiting for her learn call, kept in her memory folder so
/// they outlive a suspension, the app being killed and a relaunch. One small JSON file beside memory.sqlite3, with
/// HerMemoryFiles' protection (readable once he has unlocked the phone after it started), at most `cap` exchanges
/// (the oldest go first), and gone with the folder on Delete All. Holds his words: it is never logged or sent.
public struct LearnQueueFile: Sendable {
    public static let fileName = "learn-queue.json"
    /// About a day of steady talk waiting with her mind unloaded; more than this and the oldest go.
    public static let cap = 32

    public struct Entry: Codable, Sendable, Equatable {
        public var turnId: String
        public var user: String
        public var reply: String
        /// How many times a learn call on this exchange was cut by a new turn (one retry, then it is dropped).
        public var cuts: Int
        public init(turnId: String, user: String, reply: String, cuts: Int = 0) {
            (self.turnId, self.user, self.reply, self.cuts) = (turnId, user, reply, cuts)
        }
    }

    public typealias Write = @Sendable (Data, URL) throws -> Void

    public let url: URL
    private let write: Write

    /// The options every write uses: atomic, and on the phone HerMemoryFiles.protection.
    public static var writeOptions: Data.WritingOptions {
        #if os(iOS) || os(watchOS) || os(tvOS) || os(visionOS)
        [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        #else
        [.atomic]
        #endif
    }

    public init(folder: URL, write: @escaping Write = { data, url in try data.write(to: url, options: LearnQueueFile.writeOptions) }) {
        self.url = folder.appendingPathComponent(Self.fileName)
        self.write = write
    }

    /// What was waiting when the app last saved; empty when there is no file or it cannot be read (the phone not yet
    /// unlocked since it started, or a damaged file: nothing waits rather than a crash).
    public func load() -> [Entry] {
        guard let data = try? Data(contentsOf: url), let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return Array(entries.suffix(Self.cap))
    }

    /// Saves `entries` (an empty queue removes the file). Never throws: a failed save leaves the last one, and the
    /// learner keeps its queue in memory meanwhile.
    @discardableResult
    public func save(_ entries: [Entry]) -> Bool {
        if entries.isEmpty { remove(); return true }
        guard let data = try? JSONEncoder().encode(Array(entries.suffix(Self.cap))) else { return false }
        return (try? write(data, url)) != nil
    }

    public func remove() { try? FileManager.default.removeItem(at: url) }
}
