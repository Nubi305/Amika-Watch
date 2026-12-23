import Foundation

// Review fable-app item 12 (docs/reviews/fable-app.md): his words that wait on the iPhone (the turns waiting for her
// brain on the Mac, the Chat cache, what her hands booked, his cached core facts) were in UserDefaults, which goes into iCloud and computer
// backups. They now live in small files in one folder that is kept out of backups and readable only once he has
// unlocked the phone since it started (completeUntilFirstUserAuthentication, as her memory: HerMemoryFiles). A value
// still in UserDefaults from an older build moves to its file once, and the key goes.
// The app's PhoneProtectedFolders sets the class and the backup flag on the folder; the tests fake it (Linux has no
// data protection). Not measured: iOS applying the class and leaving the folder out of a real backup.

/// One small file of his in the private folder.
public struct PrivateFile: Sendable {
    public static let protection = DataProtection.completeUntilFirstUserAuthentication

    public let folder: URL
    public let name: String
    public var url: URL { folder.appendingPathComponent(name) }

    public init(folder: URL, name: String) {
        self.folder = folder
        self.name = name
    }

    /// The folder made (with its class, out of backups) before the first write; a write that fails keeps nothing.
    /// True when `data` is on disk.
    @discardableResult
    public func write(_ data: Data?, files: ProtectedFolders) -> Bool {
        guard let data else { remove(); return false }
        do {
            try files.make(folder, protection: Self.protection)
            try data.write(to: url, options: Self.writing)
            return true
        } catch {
            remove()  // never a half-written file of his; the caller's state stays in memory for this run
            return false
        }
    }

    public func read() -> Data? { try? Data(contentsOf: url) }

    public func remove() { try? FileManager.default.removeItem(at: url) }

    /// Once: what an older build left in UserDefaults under `key` moves to this file (unless the file is already
    /// there), and the key is removed either way. Returns the file's data after the move.
    @discardableResult
    public func migrate(from defaults: UserDefaults, key: String, files: ProtectedFolders) -> Data? {
        if let old = defaults.data(forKey: key) {
            if read() == nil { write(old, files: files) }
            defaults.removeObject(forKey: key)
        }
        return read()
    }

    static var writing: Data.WritingOptions {
        #if os(iOS) || os(watchOS) || os(visionOS)
        [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        #else
        [.atomic]
        #endif
    }
}

/// The files kept there, by name (one folder: Delete All removes it whole).
public enum PrivateFiles {
    public static let folderName = "Private"
    public static let outbox = "phone-brain-outbox.json"
    public static let chat = "chat-cache.json"
    public static let hands = "hands-ledger.json"
    /// His core facts from the last good recall (PhoneMemoryCache), for when the Mac is away.
    public static let memoryCache = "phone-memory-cache.json"
    /// watch-real: the unconfirmed reply's text for the Watch (ReplyLedger.Kept), across an iPhone relaunch.
    public static let replyKept = "reply-kept.json"
    /// needs-you: what waits on the person (NeedsYouFile): reminder titles, their questions, approval details.
    public static let needsYou = NeedsYouFile.name
    /// smart-home: the names of the devices and scenes they let her change (HomeBook), cached for Settings.
    public static let home = HomeBook.fileName
    /// place-remind: the places she watches for place reminders, home and work, and their words (PlaceBook). Never
    /// where they have been.
    public static let placeReminders = "place-reminders.json"
    /// her-messages: the people she answers for them, her ledger and the replies she holds (HerMessages.State).
    public static let herMessages = "her-messages.json"
    /// Round 3: birthdays and our dates (DatesBook): people's names, their dates and their words about them.
    public static let dates = "dates.json"
    /// Round 3: their habits (HabitsBook): the names they gave and the days done.
    public static let habits = "habits.json"
    /// Round 3: her own notes to raise later (NotesBook), apart from their reminders.
    public static let herNotes = "her-notes.json"
    /// her-morning: tomorrow's pack (TomorrowPack): the coming day's events, reminders and what they told her about it.
    public static let tomorrow = "tomorrow-pack.json"
    /// awake-2: the last place the iPhone saw them at, and home and work as it learned them (Whereabouts). One place,
    /// never a trail of where they have been.
    public static let whereabouts = "whereabouts.json"
    /// awake-2: her lines written ahead (KeptLines): her words and a hash of the facts each rests on.
    public static let keptLines = "kept-lines.json"
    public static let all = [outbox, chat, hands, memoryCache, replyKept, needsYou, home, placeReminders, herMessages, dates,
                             habits, herNotes, tomorrow, whereabouts, keptLines]
}

/// Delete All and a turn in flight (review fable-app item 12): a turn that began before a wipe files nothing after it.
/// `start` when the turn begins, `wipe` at Delete All, and `current` before anything of the turn is kept.
public struct WipeFence: Sendable, Equatable {
    /// How many turn ids are remembered; an id forgotten (or never started) counts as current.
    public static let remembered = 64

    public private(set) var generation = 0
    private var started: [String: Int] = [:]
    private var order: [String] = []

    public init() {}

    public mutating func start(_ id: String) {
        if started[id] == nil { order.append(id) }
        started[id] = generation
        if order.count > Self.remembered {
            let gone = order.removeFirst()
            started[gone] = nil
        }
    }

    public mutating func wipe() { generation += 1 }

    /// False when Delete All came after this turn began.
    public func current(_ id: String) -> Bool { started[id].map { $0 == generation } ?? true }

    /// Whether turn `id` was started (and is still remembered).
    public func knows(_ id: String) -> Bool { started[id] != nil }

    /// A piece of turn `id` (a chunk of her streamed reply to the Watch) goes out only while the turn is current
    /// (fable-review-app round 11): after Delete All nothing more of a turn from before it is sent. Returns whether
    /// it was sent.
    @discardableResult
    public func forward<T>(_ id: String, _ item: T, _ send: (T) -> Void) -> Bool {
        guard current(id) else { return false }
        send(item)
        return true
    }
}

/// Every reply the iPhone sends the Watch passes here (fable-review-core round 13, 13-2): her streamed reply from the
/// Bridge, from her mind or Lite, a fixed line, a Look's answer, a lost chunk sent again. A reply of a turn that began
/// before Delete All never goes out after it, whichever path made it. A turn begins when the Watch asks (Talk, Text,
/// Look: `heard`), when the iPhone starts one (`began`), or at its first reply when neither was seen.
public struct WatchReplyFence: Sendable, Equatable {
    private var fence = WipeFence()

    public init() {}

    public mutating func began(_ id: String) {
        guard !id.isEmpty, !fence.knows(id) else { return }
        fence.start(id)
    }

    /// A message from the Watch: a Talk, Text or Look request begins its turn.
    public mutating func heard(_ message: WCMessage) {
        switch message {
        case .talkRequest(let chunk): began(chunk.id)
        case .textRequest(let request): began(request.id)
        case .lookRequest(let ask): began(ask.id)
        default: break
        }
    }

    public mutating func wipe() { fence.wipe() }

    /// False when Delete All came after turn `id` began (an id never seen counts as current).
    public func current(_ id: String) -> Bool { fence.current(id) }

    /// The turn a message to the Watch is a reply of (her words, voice or a Look's answer); nil for anything else.
    public static func replyId(_ message: WCMessage) -> String? {
        switch message {
        case .talkReply(let chunk): chunk.id
        case .lookReply(let answer): answer.id
        case .errandResult(let push): push.id  // ways-in: an errand's result, fenced as her replies are
        default: nil
        }
    }

    /// Whether `message` may go to the Watch now.
    public mutating func allows(_ message: WCMessage) -> Bool {
        guard let id = Self.replyId(message) else { return true }
        began(id)  // first seen at its reply: it began after the last Delete All, or it would be known
        return fence.current(id)
    }
}

/// Which of the iPhone's talk_reply chunks belong to the Watch's Talk turn (fable-review-app round 11): the turn's own
/// id, never an empty one. Delete All clears the Watch's turn id, so a chunk the iPhone sent before its wipe matches
/// nothing: it is not shown, saved, spoken or announced after it.
public enum TalkReplyMatch {
    public static func matches(_ replyId: String, talkId: String) -> Bool { !talkId.isEmpty && replyId == talkId }
}
