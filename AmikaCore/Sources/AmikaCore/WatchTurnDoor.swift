import Foundation

/// The Watch turn door's own state, moved here from PhoneModel with no change of behaviour (lead after round 53), so a
/// Linux test can drive it with every interleaving of Watch Talks, Texts, Stops and Delete Alls. PhoneModel keeps every
/// call site and every side effect (her mind, the Watch link, the voice, the Lab); the door decides and keeps:
/// - the Talks half arrived (`assemblers`) and the ones over (`finished`: a late resend never makes a second turn);
/// - 48-2: the Talks from before the wipe's start (`dropped`), whose chunks are dropped and whose last one is answered;
/// - 42-1 and 46-2: whether Delete All runs (`wiping`, counted over overlapping runs) and when the first began;
///   `refusesTurns` adds the marker of a Delete All the app was killed in (read through `marker`).
/// The notice over the field (DeleteAll.Notice) stays in PhoneModel, where the view observes it.
public struct WatchTurnDoor {
    public typealias Entry = (assembler: ChunkAssembler, sessionId: String)

    public private(set) var assemblers: [String: Entry] = [:]
    public private(set) var finished = FinishedTalks()
    public private(set) var dropped: Set<String> = []
    public private(set) var wiping = false
    public private(set) var wipeStartedAt: Date?
    public private(set) var runs = DeleteAll.Runs()
    /// 42-1: true while a Delete All the app was killed in waits to finish (DeleteAll.Unfinished.pending).
    private let marker: () -> Bool

    public init(marker: @escaping () -> Bool) {
        self.marker = marker
    }

    /// 42-1: while Delete All runs (or one the app was killed in waits to finish at launch), no turn is taken.
    public var refusesTurns: Bool { wiping || marker() }

    // MARK: - a Watch Talk's chunk (talk_request)

    public enum ChunkStep: Equatable, Sendable {
        /// A late resend after the turn finished (review B1): nothing.
        case finishedAlready
        /// 48-2: said before Delete All, arriving after it: dropped; `refuse` at its last chunk (the fixed line).
        case dropped(refuse: Bool)
        /// 46-1: said while Delete All runs: none of it kept; `refuse` at its last chunk.
        case refused(refuse: Bool)
        /// A turn: PhoneModel takes the chunk (`add`) and its side effects.
        case take
    }

    public mutating func chunk(_ chunk: TalkChunk) -> ChunkStep {
        guard !finished.contains(chunk.id) else { return .finishedAlready }
        guard !dropped.contains(chunk.id), !DeleteAll.saidBefore(chunk.timestamp, wipeStartedAt: wipeStartedAt) else {
            dropped.insert(chunk.id)
            guard chunk.isFinal else { return .dropped(refuse: false) }
            dropped.remove(chunk.id)
            assemblers[chunk.id] = nil
            finished.insert(chunk.id)
            return .dropped(refuse: true)
        }
        guard !refusesTurns else {
            guard chunk.isFinal else { return .refused(refuse: false) }
            assemblers[chunk.id] = nil
            finished.insert(chunk.id)
            return .refused(refuse: true)
        }
        return .take
    }

    /// The chunk of a turn taken, into its assembler (a new one when it is the first heard).
    public mutating func add(_ chunk: TalkChunk, at now: TimeInterval) {
        var entry = assemblers[chunk.id] ?? (ChunkAssembler.iPhone(startedAt: now), chunk.sessionId)
        entry.assembler.add(index: chunk.chunkIndex, data: chunk.audioData, isFinal: chunk.isFinal, total: chunk.totalChunks, at: now)
        assemblers[chunk.id] = entry
    }

    // MARK: - a Watch Text (text_request)

    /// 48-2 (typed before Delete All, arriving after it) and 46-1 (typed while it runs): the fixed line, nothing kept.
    public func refusesText(saidAt timestamp: TimeInterval) -> Bool {
        DeleteAll.saidBefore(timestamp, wipeStartedAt: wipeStartedAt) || refusesTurns
    }

    // MARK: - talk_start, talk_interrupted

    /// The 5 s "no chunk" clock starts now (spec 22.3), unless the Talk began before Delete All (48-2: dropped, its
    /// last chunk answered) or Delete All runs (42-1, 46-1: no clock; its last chunk gets the fixed line).
    public mutating func talkStart(id: String, sessionId: String, startedAt: TimeInterval, at now: TimeInterval) {
        guard !DeleteAll.saidBefore(startedAt, wipeStartedAt: wipeStartedAt) else { dropped.insert(id); return }
        guard !refusesTurns else { return }
        if assemblers[id] == nil, !finished.contains(id) {
            assemblers[id] = (ChunkAssembler.iPhone(startedAt: now), sessionId)
        }
    }

    /// The Watch stopped the turn: it is over (49-3: a dropped talk too).
    public mutating func stopped(_ id: String) {
        assemblers[id] = nil
        finished.insert(id)
        dropped.remove(id)
    }

    // MARK: - the assemblers' clock

    public struct Due: Sendable {
        public var id: String
        public var sessionId: String
        public var next: ChunkAssembler.Next
    }

    /// Each Talk half arrived, asked what is next; a Talk complete, given up on gaps or timed out is over here.
    public mutating func poll(at now: TimeInterval) -> [Due] {
        var due: [Due] = []
        for (id, entry) in assemblers {
            var assembler = entry.assembler
            let next = assembler.next(at: now)
            assemblers[id]?.assembler = assembler
            switch next {
            case .wait, .requestRetransmit:
                break
            case .complete, .proceedWithGaps, .timedOut:
                assemblers[id] = nil
                finished.insert(id)
            }
            due.append(Due(id: id, sessionId: entry.sessionId, next: next))
        }
        return due
    }

    // MARK: - Delete All

    /// 46-2: a second Delete All while one runs: only the first sets the start (48-2).
    public mutating func wipeBegins(at now: Date) {
        if runs.begin() { wipeStartedAt = now }
        wiping = true
    }

    /// True when the last run has returned: turns are taken again and the dropped Talks are let go (49-3: bounded).
    public mutating func wipeEnds() -> Bool {
        guard runs.end() else { return false }
        wiping = false
        dropped = []
        return true
    }

    /// wipeThisPhone: every Talk half arrived is over. 49-3: one whose last chunk had already come (it waited for a
    /// gap) is returned, to get the late line once; the others are dropped (48-2: their last chunk is answered).
    public mutating func wipeAssemblers() -> [(id: String, sessionId: String)] {
        var late: [(id: String, sessionId: String)] = []
        for (id, entry) in assemblers {
            if entry.assembler.expectedCount != nil {
                finished.insert(id)
                late.append((id, entry.sessionId))
            } else {
                dropped.insert(id)
            }
        }
        assemblers = [:]
        return late
    }
}
