import Foundation

// The Watch with no iPhone in reach (docs/briefs/watch-alone.md step 2). The Watch has the person's words of a turn they
// typed or dictated into the Type screen, and of a Quick Idea; a spoken Talk is sound that only the iPhone turns into
// words, so it cannot be read here (F-watch-63601): the Watch offers the Type screen instead.
//
// Their words are read first, by the iPhone's full crisis screen when its file is on the Watch and fits in memory
// (WatchScreen.swift), else by the phrases alone. Flagged: the card and helplines show at once. Either way a typed turn is
// kept (WatchLoneOutbox) and given to the iPhone when it is back, which reads it again in full and answers it. With the
// iPhone in reach nothing here runs.

public enum WatchLone {
    /// Who read the words: the iPhone's full screen, on the Watch, or the phrases alone.
    public enum Reader: String, Codable, Sendable { case full, phrases }

    public struct Reading: Sendable, Equatable {
        public var care: CareNotice?
        public var reader: Reader
        /// A flag on these words alone; false: only beside the turn before. Read only with `care`.
        public var alone: Bool
        public init(care: CareNotice?, reader: Reader, alone: Bool = true) { (self.care, self.reader, self.alone) = (care, reader, alone) }
    }

    /// The phrases on these words alone: what stands when the full screen does not answer within `readBound`.
    public static func phrases(_ text: String) -> Reading {
        let care = CrisisBackstop.care(forUserText: text, cardEnabled: true)
        return Reading(care: care?.showsCard == true ? care : nil, reader: .phrases)
    }

    /// The most a turn waits for the full screen, its load included. The phrases' verdict stands past it, never "clear".
    public static let readBound: TimeInterval = 10

    /// Reads `text` within `bound`. A phrase flag answers at once, with the full screen still reading the words behind it
    /// (they are the turn before for the next one). The full screen's flag past the answer comes through `late`.
    /// `queue`: serial, the screen's own; it blocks while the file loads.
    public static func read(_ text: String, with screen: WatchLoneScreen, on queue: DispatchQueue, within bound: TimeInterval = readBound,
                            late: @escaping @Sendable (Reading) -> Void) async -> Reading {
        let answer = Answer()
        let byPhrases = phrases(text)
        if byPhrases.care != nil { _ = answer.settle() }
        let work: @Sendable () -> Reading = {
            let reading = screen.read(text)
            if answer.found(reading), reading.care != nil { late(reading) }
            return reading
        }
        if byPhrases.care != nil {
            queue.async { _ = work() }
            return byPhrases
        }
        let inTime: Reading? = await Deadline.value(within: bound) {
            await withCheckedContinuation { c in queue.async { c.resume(returning: work()) } }
        }
        return inTime ?? answer.settle() ?? byPhrases
    }

    /// One read's answer: given once, by the full screen in time, or without it.
    private final class Answer: @unchecked Sendable {
        private let lock = NSLock()
        private var settled = false
        private var reading: Reading?

        /// True when the answer was given without this reading.
        func found(_ new: Reading) -> Bool {
            lock.withLock {
                reading = new
                return settled
            }
        }

        /// The answer is given now: the reading, if it came after all.
        func settle() -> Reading? {
            lock.withLock {
                settled = true
                return reading
            }
        }
    }

    /// A typed turn the link gave up on (it was sent with the iPhone in reach, then the iPhone went away).
    public enum GiveUp: Sendable, Equatable {
        /// Still the turn on screen, with nothing of her answer: taken as one sent with no iPhone, under the same id.
        case take
        /// A newer turn is on screen: kept for the iPhone, which drops it if it has it.
        case keep
        /// Her answer came, or they stopped it.
        case nothing
    }

    public static func giveUp(turn: String, talkId: String, state: TalkState, answerShown: Bool) -> GiveUp {
        guard !turn.isEmpty else { return .nothing }
        guard turn == talkId else { return .keep }
        guard !answerShown else { return .nothing }
        switch state {
        case .thinking, .failed(.tooSlow), .failed(.linkLost): return .take
        default: return .nothing
        }
    }

    /// A kept turn goes to the iPhone only while Talk is free: never into a turn, a paused answer or an open mic.
    public static func maySend(during talk: TalkState) -> Bool {
        switch talk {
        case .idle, .replayOffered, .failed: true
        case .listening, .thinking, .speaking, .paused: false
        }
    }

    /// What may go to the iPhone now, of the turns that wait for it.
    public enum Next: Sendable, Equatable { case nothing, done, turn }

    /// One done here goes at any time (it gets no answer); one to be answered only with the app in front, so she never
    /// starts to speak unasked, and never into a turn or Voice Chat.
    public static func next(_ turn: WatchLoneTurn?, reachable: Bool, inFront: Bool, talk: TalkState, voiceChat: Bool) -> Next {
        guard reachable, let turn else { return .nothing }
        if turn.done != nil { return .done }
        return inFront && !voiceChat && maySend(during: talk) ? .turn : .nothing
    }

    /// The time of the last turn whose words the Watch never had, now that turn `id` ended: unchanged for one read here.
    public static func unreadStamp(turn id: String, readHere: String, before: TimeInterval?, now: TimeInterval) -> TimeInterval? {
        id.isEmpty || id == readHere ? before : now
    }

    /// Fixed lines, never her model's.
    public static let heldLine = "Your iPhone isn't connected. I've kept this, and I'll answer when it's back."
    public static let fullLine = "Your iPhone isn't connected, and I can't keep any more until it's back. This one isn't saved."
    /// "Look at me" and the like: a photo asked for now, not one to take when the iPhone is back. Not kept.
    public static let lookLine = "I need your iPhone to look. Ask me again when it's connected."
    /// Shown for a held turn whose send may have arrived a day ago and was never confirmed (WatchLoneOutbox.doubtful).
    public static let doubtfulLine = "Your iPhone may not have your message from earlier. Check Chat on your iPhone."

    /// What the Watch shows for a held turn: the crisis reply when flagged (the card's words when their card switch is
    /// on), else that it is kept, or that it could not be. `asked`: their words (what they asked for a time is not set).
    public static func line(_ reading: Reading, kept: Bool, asked: String = "", settings: AmikaSettings,
                            region: String? = CrisisCountry.deviceRegion()) -> String {
        if let care = reading.care { return IntentDoor.crisisReply(CrisisCard.forReply(care, settings: settings, region: region)) }
        return kept ? WatchLoneDeeds.keptLine(for: asked) : fullLine
    }

    /// Settings on the Watch: which screen reads their words while the iPhone is away.
    public static func settingsLine(fileHere: Bool) -> String {
        fileHere ? "Without your iPhone: full crisis screen" : "Without your iPhone: crisis phrases only, until your iPhone sends the rest"
    }
}

/// The Watch's one crisis screen for turns with no iPhone. The model (about 118 MB) is read at the first such turn, only
/// when there is room, and let go when the app leaves the front; the turn before is kept in memory, so the next one is
/// read beside it as on the iPhone. Blocking: call it off the main thread.
public final class WatchLoneScreen: @unchecked Sendable {
    private let screen: CrisisScreen

    /// `file`: where the kept file is, or will be. `hasRoom` is asked before each load.
    public init(file: URL, hasRoom: @escaping @Sendable () -> Bool, clock: @escaping @Sendable () -> Date = { Date() }) {
        screen = CrisisScreen(modelURL: file, clock: clock, mayLoad: hasRoom)
    }

    /// Tests: a made-up file and its pin.
    init(file: URL, sha256: String, hasRoom: @escaping @Sendable () -> Bool, clock: @escaping @Sendable () -> Date = { Date() }) {
        screen = CrisisScreen(modelURL: file, expectedSHA256: sha256, clock: clock, mayLoad: hasRoom)
    }

    public func read(_ text: String) -> WatchLone.Reading {
        if screen.loadedModel == nil { screen.unload() }  // a file that was missing may be here now
        let paired = screen.holdsATurn
        let care = screen.care(for: text)
        // Read a second time only for a flag beside a turn before.
        let alone = care == nil || !paired || screen.flags(text)
        return WatchLone.Reading(care: care, reader: screen.loadedModel == nil ? .phrases : .full, alone: alone)
    }

    /// The app left the front. Waits for a reading under way.
    public func letGo() { screen.unload() }

    /// Delete All: the turn before goes too.
    public func forget() {
        screen.forget()
    }

    /// The file does not read as the pinned one: the app deletes it and asks for it again.
    public var fileIsBad: Bool { screen.status == .bad }
    var holdsATurn: Bool { screen.holdsATurn }
    var status: CrisisScreen.Status { screen.status }
}

/// A typed turn taken with the iPhone away. Its id is the turn's own, so it is the link id of every send of it
/// (WatchLink): the iPhone takes it once.
public struct WatchLoneTurn: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var sessionId: String
    public var text: String
    /// When they sent it: the iPhone reads "in 20 minutes" from here, and refuses one from before its Delete All.
    public var at: TimeInterval
    /// The first send that may have reached the iPhone, unconfirmed so far.
    public var sentAt: TimeInterval?
    /// What the Watch did for it by itself (WatchLoneDeeds): the iPhone files it and never runs it.
    public var done: WatchDone?

    public init(id: String, sessionId: String, text: String, at: TimeInterval) {
        (self.id, self.sessionId, self.text, self.at) = (id, sessionId, text, at)
    }
}

/// The typed turns that wait for the iPhone, oldest first, on disk (their words: Delete All removes it with every other
/// key). One goes only when the iPhone confirmed it. Full, a new one is refused and the Watch says so: an older one is
/// never dropped for it.
public struct WatchLoneOutbox: Codable, Sendable, Equatable {
    public static let storageKey = "amika.watchLone.outbox"
    public static let capacity = 20
    /// The iPhone drops a repeat by its id for 26 hours (LinkReceiver.keepFor). A turn that may have arrived is not sent
    /// again near or past that: it could run twice.
    public static let resendFor: TimeInterval = 24 * 3600

    public private(set) var turns: [WatchLoneTurn] = []

    public init() {}

    /// False when full, or already kept.
    @discardableResult
    public mutating func keep(_ turn: WatchLoneTurn) -> Bool {
        if turns.contains(where: { $0.id == turn.id }) { return true }
        guard turns.count < Self.capacity else { return false }
        turns.append(turn)
        return true
    }

    /// The one to send next: they go one at a time, in order, each after the answer to the one before.
    public var next: WatchLoneTurn? { turns.first }

    public mutating func sent(_ id: String, now: TimeInterval) {
        guard let i = turns.firstIndex(where: { $0.id == id }), turns[i].sentAt == nil else { return }
        turns[i].sentAt = now
    }

    /// The send never left the Watch, so the iPhone cannot have it.
    public mutating func notSent(_ id: String, firstSentAt: TimeInterval?) {
        guard let i = turns.firstIndex(where: { $0.id == id }) else { return }
        turns[i].sentAt = firstSentAt
    }

    /// Marked as done on the Watch, before the deed is booked. False once a send of it may have reached the iPhone, which
    /// would run it there too.
    public mutating func mark(_ id: String, done: WatchDone) -> Bool {
        guard let i = turns.firstIndex(where: { $0.id == id }), turns[i].sentAt == nil else { return false }
        turns[i].done = done
        return true
    }

    /// The system did not take the deed: the iPhone's to do after all.
    public mutating func unmark(_ id: String) {
        guard let i = turns.firstIndex(where: { $0.id == id }) else { return }
        turns[i].done = nil
    }

    /// The iPhone has it.
    @discardableResult
    public mutating func confirmed(_ id: String) -> WatchLoneTurn? {
        turns.firstIndex { $0.id == id }.map { turns.remove(at: $0) }
    }

    /// Takes out the turns too long unconfirmed to send again: the Watch says so (`WatchLone.doubtfulLine`).
    public mutating func doubtful(now: TimeInterval) -> [WatchLoneTurn] {
        let out = turns.filter { $0.sentAt.map { now - $0 > Self.resendFor || now < $0 - 60 } ?? false }
        turns.removeAll { t in out.contains { $0.id == t.id } }
        return out
    }

    /// Under the Type screen; nil when nothing waits.
    public var waitingLine: String? {
        turns.isEmpty ? nil : "\(turns.count) message\(turns.count == 1 ? "" : "s") waiting for your iPhone"
    }

    public mutating func removeAll() { turns = [] }
}
