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
    /// 48-2: the Talks from before the wipe's start, each with when its last chunk came (sha 2, find 2: one that
    /// comes back after the wipe ended leaves at a door event once that is `droppedFor` old; no timer). 63-1: those
    /// the wipe dropped stay for `droppedFor` after the last run ends, counted from the first door event after it.
    public private(set) var droppedAt: [String: TimeInterval] = [:]
    public var dropped: Set<String> { Set(droppedAt.keys) }
    /// TalkMachine.giveUpAfter + 20 s: by then the Watch has given up on that Talk long ago.
    public static let droppedFor = TalkMachine.giveUpAfter + 20
    /// Sha 2, find 1: a Talk first seen while Delete All runs, with when it was last heard. It gets the fixed line
    /// once, at its last chunk or when no chunk came for ChunkAssembler.startTimeout (`refusedDue`), whichever is
    /// first, even once the wipe has ended. No assembler, no audio, no ask for a chunk, no turn (42-1, 46-1).
    public private(set) var refusing: [String: (heardAt: TimeInterval, sessionId: String)] = [:]
    public private(set) var wiping = false
    public private(set) var wipeStartedAt: Date?
    public private(set) var runs = DeleteAll.Runs()
    /// 42-1: true while a Delete All the app was killed in waits to finish (DeleteAll.Unfinished.pending).
    private let marker: () -> Bool

    /// `wipeStartedAt`: the last Delete All's start as saved before this launch (DeleteAll.LastStart).
    public init(marker: @escaping () -> Bool, wipeStartedAt: Date? = nil) {
        self.marker = marker
        self.wipeStartedAt = wipeStartedAt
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

    public mutating func chunk(_ chunk: TalkChunk, at now: TimeInterval) -> ChunkStep {
        letGoOfDropped(at: now)
        guard !finished.contains(chunk.id) else { return .finishedAlready }
        // A Talk first heard while Delete All runs keeps its clock even when a later run begins (find 1: one line).
        if refusing[chunk.id] != nil { return refused(chunk, at: now) }
        guard droppedAt[chunk.id] == nil, !DeleteAll.saidBefore(chunk.timestamp, wipeStartedAt: wipeStartedAt) else {
            droppedAt[chunk.id] = now
            guard chunk.isFinal else { return .dropped(refuse: false) }
            droppedAt[chunk.id] = nil
            assemblers[chunk.id] = nil
            finished.insert(chunk.id)
            return .dropped(refuse: true)
        }
        guard !refusesTurns else { return refused(chunk, at: now) }
        return .take
    }

    private mutating func refused(_ chunk: TalkChunk, at now: TimeInterval) -> ChunkStep {
        guard chunk.isFinal else {
            refusing[chunk.id] = (now, chunk.sessionId)
            return .refused(refuse: false)
        }
        refusing[chunk.id] = nil
        assemblers[chunk.id] = nil
        finished.insert(chunk.id)
        return .refused(refuse: true)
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
        letGoOfDropped(at: now)
        guard refusing[id] == nil, !DeleteAll.saidBefore(startedAt, wipeStartedAt: wipeStartedAt) else {
            if refusing[id] != nil { refusing[id]?.heardAt = now } else { droppedAt[id] = now }
            return
        }
        guard !refusesTurns else {
            if !finished.contains(id) { refusing[id] = (now, sessionId) }  // find 1: its clock starts
            return
        }
        if assemblers[id] == nil, !finished.contains(id) {
            assemblers[id] = (ChunkAssembler.iPhone(startedAt: now), sessionId)
        }
    }

    /// The Watch stopped the turn: it is over (49-3: a dropped talk too).
    public mutating func stopped(_ id: String) {
        assemblers[id] = nil
        finished.insert(id)
        droppedAt[id] = nil
        refusing[id] = nil
    }

    // MARK: - the assemblers' clock

    public struct Due: Sendable {
        public var id: String
        public var sessionId: String
        public var next: ChunkAssembler.Next
    }

    /// Each Talk half arrived, asked what is next; a Talk complete, given up on gaps or timed out is over here.
    public mutating func poll(at now: TimeInterval) -> [Due] {
        letGoOfDropped(at: now)
        var due: [Due] = []
        for (id, entry) in assemblers where droppedAt[id] == nil {  // 63-1: a dropped Talk's audio is never handed out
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

    /// Find 1: the Talks from during the wipe that no chunk came for in ChunkAssembler.startTimeout: each is over
    /// here and gets the fixed line once (PhoneModel.checkAssemblers).
    public mutating func refusedDue(at now: TimeInterval) -> [(id: String, sessionId: String)] {
        // Reviewer 59-1: an id can be on the clock and in `assemblers` at once (a resend or talk_start after the wipe
        // began, before wipeAssemblers); whatever answered it first (wipeAssemblers' late line, its last chunk, a
        // Stop, a timeout) put it in `finished`, and a finished id gets no second line. One check here covers them all.
        refusing = refusing.filter { !finished.contains($0.key) }
        let due = refusing.filter { now - $0.value.heardAt >= ChunkAssembler.startTimeout }.keys.sorted()
        return due.map { id in
            let sessionId = refusing.removeValue(forKey: id)?.sessionId ?? ""
            assemblers[id] = nil  // and the other way round: its line went, so wipeAssemblers has nothing of it
            finished.insert(id)
            return (id, sessionId)
        }
    }

    /// Find 2: a Talk from before the wipe whose last chunk came `droppedFor` ago is let go (bounded, no timer).
    private mutating func letGoOfDropped(at now: TimeInterval) {
        guard !wiping else { return }
        if droppedAgeFromNextEvent {  // 63-1: the first door event after the last run ends starts their age again
            droppedAgeFromNextEvent = false
            for id in droppedAt.keys { droppedAt[id] = now }
            return
        }
        droppedAt = droppedAt.filter { now - $0.value < Self.droppedFor }
    }

    /// Reviewer 63-1 (lead's ruling): the Talks the wipe dropped stay dropped for `droppedFor` after the last run
    /// ends, not forgotten at its end: a resend of one, stamped with the resend's time (after the wipe began), is then
    /// still dropped (its last chunk gets 49-3's late line), never taken as a new turn.
    private var droppedAgeFromNextEvent = false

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
        for id in droppedAt.keys { assemblers[id] = nil }  // wipeAssemblers has done this in the app; not left to it alone
        droppedAgeFromNextEvent = !droppedAt.isEmpty
        return true
    }

    /// wipeThisPhone: every Talk half arrived is over. 49-3: one whose last chunk had already come (it waited for a
    /// gap) is returned, to get the late line once; the others are dropped (48-2: their last chunk is answered).
    public mutating func wipeAssemblers(at now: TimeInterval) -> [(id: String, sessionId: String)] {
        var late: [(id: String, sessionId: String)] = []
        for (id, entry) in assemblers {
            if entry.assembler.expectedCount != nil {
                finished.insert(id)
                late.append((id, entry.sessionId))
            } else {
                droppedAt[id] = now
            }
        }
        assemblers = [:]
        return late
    }
}
