import Foundation
import Testing
@testable import AmikaCore

/// Lead after round 53 (the WatchTurnDoor move, sha 2): every interleaving of Watch Talks, Texts, Stops, lost and
/// resent chunks, failed sends, the Watch's asks, an iPhone relaunch and Delete All runs, driven through the real
/// pieces: WatchTurnDoor (the door's state, moved out of PhoneModel), the manager's replay (Round52KeptReplyTests.Link:
/// WatchReplyFence and ReplyKeeper on a real file) and DeleteAll.Notice. PhoneModel's glue around them
/// (refuseDuringWipe, an answer's steps, the order of deleteAllMyData and wipeThisPhone) is replayed in `World` in the
/// app's order; each of its awaits is a step another event can come between.
///
/// Checks, as the lead set them:
/// (a) every Watch turn ends exactly once: the iPhone ends it at most once (her last part, a fixed line, or a
///     timeout), and every turn ends (by the iPhone, by the Watch's Stop, or by the Watch's own Delete All);
/// (b) after a wipe has fenced the replies, nothing of a turn from before that wipe reaches the Watch or is kept,
///     except its fixed line;
/// (c) no turn id is on disk at the end of a wipe run;
/// (d) a crisis card once shown is never taken back (48-3: a turn taken ends the notice; a relaunch is a new app);
/// (e) droppedTalks is empty once every message has arrived and the clock has passed WatchTurnDoor.droppedFor (lead's
///     ruling on find 2: a late chunk puts the id back; it leaves at that age). Since 63-1 it is no longer emptied
///     when the last run ends: the Talks the wipe dropped stay for droppedFor after it;
/// (f) a refusal line is sent at most once per refused turn, plus once per resend the Watch asked for;
/// (g) after the last run ends, a turn started after it behaves as on a fresh install (kept, resendable, voiced);
/// (h) no state grows without bound over 10,000 steps;
/// (i) reviewer 54-1: every ask the Watch makes (reply_resume) gets an answer: parts, the line, or reply_gone, never
///     silence (a send that fails counts as answered: the Watch asks again);
/// (j) lead's ruling on find 1: a Talk first heard while Delete All runs is answered exactly once, with the fixed line
///     and nothing else, within ChunkAssembler.startTimeout of its last chunk heard (plus one 0.5 s tick);
/// (k) reviewer 63-1: no Talk the wipe dropped is taken as a turn within droppedFor after the last run ends (a resend
///     of it, stamped after the wipe began, gets the late line at its last chunk and nothing else).
/// Scripted runs first: each interleaving the reviewer found in rounds 32 to 53 that a Watch turn can meet. Then
/// seeded runs: the seeds are fixed and printed; a failure prints its seed and the shortest script that still fails
/// (steps dropped one at a time). AMIKA_INTERLEAVINGS=<count> runs that many seeds instead of the gate's count.
/// Replayed since reviewer 59-2: a resend carries the Watch's send time (the Watch stamps a resend with now), a lost
/// talk_start, a lost Text (the Watch ends it itself), a Talk none of whose messages reached the iPhone (the Watch
/// gives up), and two chunks of a Talk arriving in the other order. The Watch resends only for its current Talk
/// (WatchViewModel: chunkMissing where id == talkId; a new Talk or its own Delete All changes that) and only what the
/// iPhone asked for. With that Watch, 2000 seeds do not reach 59-1 without its fix (named runs and
/// WatchTurnDoorOneLineTests' door property do). Still not
/// replayed: a Watch clock that runs ahead of or behind the iPhone's (WatchTurnDoorOneLineTests drives the door alone
/// with one), a lost Stop, a Text or talk_start sent twice, a resend the Watch makes before the iPhone asked, and
/// messages of different turns arriving at the same instant. Reviewer 59-3 stays as it is: a failing seed is not
/// replayed by name; the printed seed and shortest script are the durable record (paste the script into a named run).
/// Not covered here: a Watch Look (36-3) and the iPhone's own door queue (39-1, 46-3, 48-5), which no Watch Talk or
/// Text goes through. Timing on a locked phone: not measured. Every text is made up.
@Suite struct WatchTurnInterleavingTests {
    typealias Link = Round52KeptReplyTests.Link

    static let gateSeeds = 2000
    static let firstSeed: UInt64 = 0x5EED_0000
    static let scriptLength = 60
    static let crisisWords = Round46WipeTests.crisisWords
    static let firstPart = "A made-up first part"
    static let lastPart = "and the made-up end."
    nonisolated(unsafe) static let defaults = UserDefaults(suiteName: "interleavings-\(UUID().uuidString)")!

    // MARK: - steps

    enum Step: Equatable, CustomStringConvertible {
        /// The Watch starts a Talk of this many chunks (talk_start and every chunk go out at once, in order).
        case talk(chunks: Int)
        /// The Watch sends a typed line (crisis words or an ordinary one).
        case text(crisis: Bool)
        /// The next message of the n-th turn that still has one in flight arrives (each turn's messages keep order).
        case arrive(Int)
        /// That next message is lost: a chunk (the Watch sends it again when the iPhone asks), a talk_start (the chunks
        /// still come), or a Text (nothing comes; the Watch gives up at TalkMachine.giveUpAfter and shows Retry).
        case lose(Int)
        /// The next two chunks of the n-th Talk arrive in the other order.
        case swap(Int)
        /// The n-th Talk's last chunk comes again (a resend, as when the iPhone asked for it late).
        case again(Int)
        /// The Watch stops the n-th Talk (talk_interrupted follows its chunks).
        case stop(Int)
        /// The clock moves on n half-seconds and the assemblers are asked what is next.
        case tick(Int)
        /// The n-th answer under way takes its next step (each await of answerAudio / answerText is one).
        case answer(Int)
        /// A Delete All begins (deleteAllMyData's synchronous start).
        case wipe
        /// The n-th Delete All run takes its next step.
        case wipeStep(Int)
        /// The next n % 3 + 1 sends to the Watch fail.
        case fail(Int)
        /// The Watch is away (true) or back.
        case away(Bool)
        /// The Watch asks for the n-th turn's parts again.
        case resend(Int)
        /// The Watch confirms the n-th turn.
        case confirm(Int)
        /// The iPhone app is killed and launched again (a wipe it was killed in is finished at launch: 42-1).
        case relaunch

        var description: String {
            switch self {
            case .talk(let n): ".talk(chunks: \(n))"
            case .text(let crisis): ".text(crisis: \(crisis))"
            case .arrive(let n): ".arrive(\(n))"
            case .lose(let n): ".lose(\(n))"
            case .swap(let n): ".swap(\(n))"
            case .again(let n): ".again(\(n))"
            case .stop(let n): ".stop(\(n))"
            case .tick(let n): ".tick(\(n))"
            case .answer(let n): ".answer(\(n))"
            case .wipe: ".wipe"
            case .wipeStep(let n): ".wipeStep(\(n))"
            case .fail(let n): ".fail(\(n))"
            case .away(let away): ".away(\(away))"
            case .resend(let n): ".resend(\(n))"
            case .confirm(let n): ".confirm(\(n))"
            case .relaunch: ".relaunch"
            }
        }
    }

    struct Failure: CustomStringConvertible {
        var check: String
        var detail: String
        /// The step it was found at; -1 for the end of the run (every message arrived, every run and answer done).
        var step: Int
        var description: String { "(\(check)) at \(step < 0 ? "the end" : "step \(step)"): \(detail)" }
    }

    final class Marker: @unchecked Sendable { var pending = false }

    // MARK: - the world: the Watch, the link, and PhoneModel's glue

    final class World {
        struct Turn {
            let id: String
            let createdAt: TimeInterval
            let text: String?
            let chunks: Int
        }
        enum Message {
            case start(id: String, startedAt: TimeInterval)
            case chunk(TalkChunk)
            case text(TextRequest)
            case stop(id: String)
        }
        struct Answer { let id: String; let text: String?; var stage = 0 }
        struct Run { var startedAt: TimeInterval?; var stage = 0 }

        let folder: URL
        var now: TimeInterval = 1_000_000
        let marker = Marker()
        var door: WatchTurnDoor
        var link: Link
        var notice = DeleteAll.Notice()
        var turns: [Turn] = []
        var queues: [[Message]] = []
        var answers: [Answer] = []
        var runs: [Run] = []

        // What the Watch did and got, and the checks' own records.
        var stoppedByWatch: Set<String> = []
        var watchWipes: [TimeInterval] = []
        var lostAtRelaunch: Set<String> = []
        /// Texts lost on the way (sendMessage): the Watch ends them itself (TalkMachine.giveUpAfter, Retry).
        var lostOnTheWay: Set<String> = []
        /// The Watch's talkId: it resends a chunk only for this turn (WatchViewModel: chunkMissing where id == talkId);
        /// a new Talk replaces it and the Watch's own Delete All (wipeThisWatch) empties it.
        var watchTalk: String?
        /// The Talks the iPhone has asked a chunk of: only those can be resent (`.again`, a resend that comes late).
        var askedFor: Set<String> = []
        /// (k): the Talks still dropped when the last run ended, and when it ended.
        var droppedAtEnd: [String: TimeInterval] = [:]
        /// Every Talk whose audio the door handed out to be answered (complete, or with gaps), in order.
        var handedOut: [String] = []
        var wipedTurns: Set<String> = []
        var ends: [String: Int] = [:]
        var refusals: [String: Int] = [:]
        var resendsAsked: [String: Int] = [:]
        var fixedReached: [String: Int] = [:]
        var got: [TalkReplyChunk] = []
        private var seenDelivered = 0
        private var seenTransferred = 0
        var failure: Failure?
        var stepIndex = 0
        var largest: [String: Int] = [:]
        /// (j): the Talks first heard while a wipe ran, when each was last heard, and when the iPhone refused each.
        var heardInWipe: Set<String> = []
        var lastHeard: [String: TimeInterval] = [:]
        var refusedAt: [String: TimeInterval] = [:]
        private var lastTick = Int(1_000_000 / 0.5)  // the half-second the clock starts at (now)

        init(folder: URL) {
            self.folder = folder
            let marker = marker
            door = WatchTurnDoor(marker: { marker.pending })
            link = Link(folder: folder, defaults: WatchTurnInterleavingTests.defaults)
        }

        var settling = false
        var lastLaunch: TimeInterval = 0
        /// When the first of the runs now overlapping began (48-2: the wipe's start; a launch run starts its own).
        var wipeStart: TimeInterval?

        func fail(_ check: String, _ detail: String) {
            if failure == nil { failure = Failure(check: check, detail: detail, step: settling ? -1 : stepIndex) }
        }

        func texts(_ k: Int) -> [String] {
            guard k < turns.count else { return [] }
            return got.filter { $0.id == turns[k].id }.map(\.textChunk)
        }

        var disk: String { Round52KeptReplyTests.everything(in: folder) }

        // MARK: the Watch's messages

        static func talkChunk(_ id: String, _ index: Int, of count: Int, at time: TimeInterval) -> TalkChunk {
            TalkChunk(id: id, sessionId: "watch-s1", audioData: Data([UInt8(index), 1, 2, 3]), chunkIndex: index,
                      totalChunks: -1, isFinal: index == count - 1, timestamp: time, context: WatchContext())
        }

        private func talkTurns() -> [Int] { turns.indices.filter { turns[$0].text == nil } }

        // MARK: one step

        /// PhoneModel's 0.5 s timer: checkAssemblers at every half-second the clock passes.
        private func advance(to time: TimeInterval) {
            while Int(time / 0.5) > lastTick {
                lastTick += 1
                now = Double(lastTick) * 0.5
                checkAssemblers()
            }
            now = time
        }

        func apply(_ step: Step) {
            advance(to: now + 0.01)
            let cardBefore = notice.care
            var turnTaken = false
            switch step {
            case .talk(let n):
                let count = max(1, min(n, 6))
                let id = String(format: "turn-%04d", turns.count)
                turns.append(Turn(id: id, createdAt: now, text: nil, chunks: count))
                watchTalk = id
                queues.append([.start(id: id, startedAt: now)] + (0..<count).map { .chunk(Self.talkChunk(id, $0, of: count, at: now)) })
            case .text(let crisis):
                let id = String(format: "turn-%04d", turns.count)
                let words = crisis ? WatchTurnInterleavingTests.crisisWords : "A made-up line about lunch"
                turns.append(Turn(id: id, createdAt: now, text: words, chunks: 0))
                queues.append([.text(TextRequest(id: id, sessionId: "watch-s1", text: words, timestamp: now, context: WatchContext()))])
            case .arrive(let n):
                let open = queues.indices.filter { !queues[$0].isEmpty }
                if !open.isEmpty { receive(queues[open[n % open.count]].removeFirst()) }
            case .lose(let n):
                let open = queues.indices.filter {
                    switch queues[$0].first { case .chunk, .start, .text: true; default: false }
                }
                if !open.isEmpty {
                    let i = open[n % open.count]
                    if case .text = queues[i].removeFirst() { lostOnTheWay.insert(turns[i].id) }
                }
            case .swap(let n):
                let open = queues.indices.filter { queues[$0].count >= 2 && queues[$0].prefix(2).allSatisfy { if case .chunk = $0 { true } else { false } } }
                if !open.isEmpty { queues[open[n % open.count]].swapAt(0, 1) }
            case .again(let n):
                // The Watch sends a chunk again only when the iPhone asks; an app launched since never asked for one
                // of a turn from before it.
                let talks = talkTurns().filter { askedFor.contains(turns[$0].id) && turns[$0].id == watchTalk }
                if !talks.isEmpty {
                    let t = turns[talks[n % talks.count]]
                    // Reviewer 59-2: a resend carries the Watch's send time (it stamps a resend with now), not the turn's.
                    queues[talks[n % talks.count]].append(.chunk(Self.talkChunk(t.id, t.chunks - 1, of: t.chunks, at: now)))
                }
            case .stop(let n):
                let talks = talkTurns().filter { !stoppedByWatch.contains(turns[$0].id) }
                if !talks.isEmpty {
                    let i = talks[n % talks.count]
                    queues[i].append(.stop(id: turns[i].id))
                    stoppedByWatch.insert(turns[i].id)  // over on the Watch at once
                }
            case .tick(let n):
                advance(to: now + Double(max(1, n)) * 0.5)
            case .answer(let n):
                if !answers.isEmpty { turnTaken = advance(n % answers.count) }
            case .wipe:
                runs.append(Run())
                advanceRun(runs.count - 1)
            case .wipeStep(let n):
                if !runs.isEmpty { advanceRun(n % runs.count) }
            case .fail(let n):
                link.failing = n % 3 + 1
            case .away(let away):
                link.reachable = !away
            case .resend(let n):
                if !turns.isEmpty {
                    let id = turns[n % turns.count].id
                    resendsAsked[id, default: 0] += 1
                    let before = (link.delivered.count, link.transferred.count, link.gone.count, link.failing)
                    link.resume(id, after: -1)
                    let after = (link.delivered.count, link.transferred.count, link.gone.count, link.failing)
                    if before == after { fail("i", "the Watch's ask for turn \(id) got no answer") }
                }
            case .confirm(let n):
                if !turns.isEmpty { link.confirm(turns[n % turns.count].id, through: 1_000) }
            case .relaunch:
                relaunch()
            }
            afterStep(cardBefore: cardBefore, turnTaken: turnTaken, relaunched: step == .relaunch)
            stepIndex += 1
        }

        // MARK: PhoneModel.handle (talk_start, talk_request, text_request, talk_interrupted)

        private var wiping: Bool { marker.pending || runs.contains { $0.stage > 0 } }

        private func heard(_ id: String) {
            if lastHeard[id] == nil, wiping, let turn = turns.first(where: { $0.id == id }), turn.text == nil,
               turn.createdAt >= (wipeStart ?? .infinity) {
                heardInWipe.insert(id)
            }
            lastHeard[id] = now
        }

        private func receive(_ message: Message) {
            switch message {
            case .start(let id, let startedAt):
                heard(id)
                door.talkStart(id: id, sessionId: "watch-s1", startedAt: startedAt, at: now)
            case .chunk(let chunk):
                heard(chunk.id)
                link.replies.heard(.talkRequest(chunk))  // PhoneConnectivityManager: a Talk begins its turn
                switch door.chunk(chunk, at: now) {
                case .finishedAlready, .dropped(refuse: false), .refused(refuse: false):
                    break
                case .dropped(refuse: true), .refused(refuse: true):
                    refuse(chunk.id, typed: nil)
                case .take:
                    if let ended = droppedAtEnd[chunk.id], now - ended < WatchTurnDoor.droppedFor {
                        fail("k", "turn \(chunk.id), dropped by the wipe, was taken \(now - ended) s after it ended")
                    }
                    door.add(chunk, at: now)
                    checkAssemblers()
                }
            case .text(let request):
                link.replies.heard(.textRequest(request))
                if door.refusesText(saidAt: request.timestamp) {
                    refuse(request.id, typed: request.text)
                } else {
                    answers.append(Answer(id: request.id, text: request.text))  // Task { await answerText }
                }
            case .stop(let id):
                door.stopped(id)
            }
        }

        /// PhoneModel.checkAssemblers.
        private func checkAssemblers() {
            for due in door.poll(at: now) {
                switch due.next {
                case .wait:
                    break
                case .requestRetransmit(let indices):
                    // The Watch sends a chunk it already sent again (SentVoiceChunks); an index it never sent is ignored.
                    askedFor.insert(due.id)
                    guard due.id == watchTalk, let i = turns.firstIndex(where: { $0.id == due.id }) else { break }
                    for index in indices where index < turns[i].chunks {
                        queues[i].append(.chunk(Self.talkChunk(due.id, index, of: turns[i].chunks, at: now)))  // 59-2
                    }
                case .complete, .proceedWithGaps:
                    handedOut.append(due.id)
                    answers.append(Answer(id: due.id, text: nil))  // Task { await answerAudio }
                case .timedOut:
                    ended(due.id, "talk_timeout")
                }
            }
            for talk in door.refusedDue(at: now) {  // find 1
                refuse(talk.id, typed: nil)
            }
        }

        private func ended(_ id: String, _ how: String) {
            ends[id, default: 0] += 1
            if ends[id]! > 1 { fail("a", "turn \(id) ended a second time (\(how))") }
        }

        /// PhoneModel.refuseDuringWipe for a Watch turn.
        private func refuse(_ id: String, typed: String?, late: Bool = false) {
            let wiping = door.refusesTurns && !late
            let line = DeleteAll.Busy.fixed(typed: typed, cardEnabled: true, wiping: wiping)
            refusals[id, default: 0] += 1
            refusedAt[id] = refusedAt[id] ?? now
            if refusals[id]! > 1 { fail("f", "turn \(id) was refused \(refusals[id]!) times") }
            ended(id, "fixed line")
            link.began(id)
            link.sendFixedLine(line, id: id, sessionId: "watch-s1")
            if line.reply.care != nil { notice.refused(line.reply, wiping: wiping) }
        }

        private func gone(_ id: String) -> Bool { !link.replies.current(id) }

        private func part(_ id: String, final: Bool) -> TalkReplyChunk {
            TalkReplyChunk(id: id, sessionId: "watch-s1", textChunk: final ? WatchTurnInterleavingTests.lastPart : WatchTurnInterleavingTests.firstPart,
                           textIsFinal: final, audioChunk: Data([9, 8, 7]), audioChunkIndex: final ? 1 : 0,
                           audioTotalChunks: final ? 2 : 0, audioIsFinal: final, avatarState: "idle", fallback: false,
                           error: "", timestamp: now)
        }

        /// answerAudio / answerText: the refusal guard, the notice, her mind's await (36-1: gone after it), her parts.
        private func advance(_ i: Int) -> Bool {
            var answer = answers[i]
            var took = false
            switch answer.stage {
            case 0:
                if door.refusesTurns {
                    answers.remove(at: i)
                    refuse(answer.id, typed: answer.text)
                    return false
                }
                notice.turnTaken()
                took = true
            case 1:
                if gone(answer.id) { answers.remove(at: i); return false }
            case 2:
                link.send(part(answer.id, final: false))
            default:
                let last = part(answer.id, final: true)
                var probe = link.replies
                if probe.allows(.talkReply(last)) { ended(answer.id, "her last part") }
                link.send(last)
                answers.remove(at: i)
                return false
            }
            answer.stage += 1
            answers[i] = answer
            return took
        }

        /// deleteAllMyData and wipeThisPhone, in their order: the start (before the first await), the replies fenced
        /// (wipeThisPhone's first line), the Talks half arrived, delete_all to the Watch, the defer.
        private func advanceRun(_ i: Int) {
            switch runs[i].stage {
            case 0:
                marker.pending = true  // DeleteAll.Unfinished.begin
                door.wipeBegins(at: Date(timeIntervalSince1970: now))
                runs[i].startedAt = now
                if !runs.contains(where: { $0.stage > 0 }) { wipeStart = now }
            case 1:
                link.wipeReplies()
                let start = wipeStart ?? runs[i].startedAt ?? now
                for turn in turns where turn.createdAt < start { wipedTurns.insert(turn.id) }
            case 2:
                for talk in door.wipeAssemblers(at: now) { refuse(talk.id, typed: nil, late: true) }
            case 3:
                watchWipes.append(now)  // delete_all reaches the Watch: its turn under way ends there
                watchTalk = nil
            default:
                if door.wipeEnds() {
                    marker.pending = false
                    notice.wipeEnded()
                    for id in door.dropped { droppedAtEnd[id] = now }  // (k)
                }
                let onDisk = disk
                if let kept = turns.first(where: { onDisk.contains($0.id) }) { fail("c", "turn \(kept.id) is on disk at the end of a wipe run") }
                runs.remove(at: i)
                return
            }
            runs[i].stage += 1
        }

        private func relaunch() {
            // The Watch sends Talks, Texts and Stops by sendMessage, never queued: what is in flight when the app is
            // killed is lost, not delivered to the new process. A turn the iPhone had not ended then ends on the Watch
            // (TalkMachine.giveUpAfter, 40 s, with Retry).
            for answer in answers { lostAtRelaunch.insert(answer.id) }
            for id in door.assemblers.keys { lostAtRelaunch.insert(id) }
            for id in door.refusing.keys { lostAtRelaunch.insert(id) }  // find 1's clock lives in memory (KNOWN_ISSUES)
            for i in queues.indices where !queues[i].isEmpty {
                lostAtRelaunch.insert(turns[i].id)
                queues[i] = []
            }
            answers = []
            runs = []
            lastLaunch = now
            askedFor = []  // the new process has asked for nothing
            let marker = marker
            door = WatchTurnDoor(marker: { marker.pending })
            link = Link(folder: folder, defaults: WatchTurnInterleavingTests.defaults)  // the kept reply from its file
            seenDelivered = 0
            seenTransferred = 0
            notice = DeleteAll.Notice()
            if marker.pending {  // the launch finishes the Delete All it was killed in
                runs.append(Run())
                advanceRun(0)
            }
        }

        // MARK: the checks after every step

        static func isFixedLine(_ chunk: TalkReplyChunk) -> Bool {
            (chunk.textChunk == DeleteAll.Busy.line || chunk.textChunk == DeleteAll.Busy.lateLine) && chunk.audioChunk == nil
        }

        private func afterStep(cardBefore: CareNotice?, turnTaken: Bool, relaunched: Bool) {
            let reached = Array(link.delivered[max(0, seenDelivered)...]) + Array(link.transferred[max(0, seenTransferred)...])
            seenDelivered = link.delivered.count
            seenTransferred = link.transferred.count
            got += reached
            for chunk in reached {
                let fixed = Self.isFixedLine(chunk)
                if wipedTurns.contains(chunk.id) && !fixed {
                    fail("b", "\"\(chunk.textChunk)\" of turn \(chunk.id), from before a wipe, reached the Watch after it")
                }
                if fixed {
                    fixedReached[chunk.id, default: 0] += 1
                    let allowed = (refusals[chunk.id] ?? 0) + (resendsAsked[chunk.id] ?? 0)
                    if fixedReached[chunk.id]! > allowed {
                        fail("f", "turn \(chunk.id)'s fixed line reached the Watch \(fixedReached[chunk.id]!) times (\(allowed) allowed)")
                    }
                }
            }
            if let kept = link.keeper.ledger.kept, wipedTurns.contains(kept.id) {
                fail("b", "turn \(kept.id), from before a wipe, is kept after it")
            }
            if cardBefore != nil, notice.care == nil, !turnTaken, !relaunched {
                fail("d", "the crisis card was taken back")
            }
            for (name, size) in [("assemblers", door.assemblers.count), ("finished", door.finished.count),
                                 ("dropped", door.dropped.count), ("answers", answers.count),
                                 ("ledger parts", link.keeper.ledger.parts.count)] {
                largest[name] = max(largest[name] ?? 0, size)
            }
        }

        // MARK: the end of a run

        /// Every run and answer done, every message arrived, the clock past every timeout; then (a), (e) and (g).
        func settle() {
            settling = true
            link.failing = 0
            link.reachable = true
            for _ in 0..<500 {
                if !runs.isEmpty { apply(.wipeStep(0)); continue }
                if queues.contains(where: { !$0.isEmpty }) { apply(.arrive(0)); continue }
                if !answers.isEmpty { apply(.answer(0)); continue }
                if !door.assemblers.isEmpty { apply(.tick(4)); continue }
                break
            }
            advance(to: now + WatchTurnDoor.droppedFor + 1)  // (e) at rest: past the age a dropped Talk leaves at
            for id in heardInWipe.sorted() where !stoppedByWatch.contains(id) && !lostAtRelaunch.contains(id) {
                let lines = got.filter { $0.id == id }
                if refusals[id] != 1 || !lines.allSatisfy(Self.isFixedLine) {
                    fail("j", "turn \(id), first heard during the wipe, got \(lines.map(\.textChunk)) (refused \(refusals[id] ?? 0) times)")
                } else if let at = refusedAt[id], let last = lastHeard[id], at > last + ChunkAssembler.startTimeout + 0.51 {
                    fail("j", "turn \(id), first heard during the wipe, got its line \(at - last) s after it was last heard")
                }
            }
            for turn in turns where (ends[turn.id] ?? 0) == 0 {
                let watchEnded = stoppedByWatch.contains(turn.id) || lostAtRelaunch.contains(turn.id) || lostOnTheWay.contains(turn.id)
                    || (turn.text == nil && lastHeard[turn.id] == nil)  // nothing of it reached the iPhone: the Watch gives up
                    || watchWipes.contains { $0 > turn.createdAt }
                if !watchEnded { fail("a", "turn \(turn.id) never ended") }
            }
            if !door.dropped.isEmpty { fail("e", "droppedTalks holds \(door.dropped.sorted()) once every message has arrived and the clock passed droppedFor") }
            if failure == nil, let fresh = freshTurn(), let reference = World.reference {
                if fresh != reference { fail("g", "a turn after the wipe: \(fresh); on a fresh install: \(reference)") }
            }
        }

        struct Fresh: Equatable, Sendable, CustomStringConvertible {
            var taken: Bool
            var parts: [String]
            var voiced: Bool
            var keptOnDisk: Bool
            var resendable: Int
            var description: String { "taken \(taken), parts \(parts), voiced \(voiced), kept \(keptOnDisk), resend \(resendable)" }
        }

        /// A Talk of two chunks with nothing in its way: what the Watch got and what is kept.
        func freshTurn() -> Fresh? {
            guard runs.isEmpty, !marker.pending else { return nil }
            apply(.talk(chunks: 2))
            let k = turns.count - 1
            let id = turns[k].id
            for _ in 0..<10 where !queues[k].isEmpty { apply(.arrive(0)) }
            let taken = answers.contains { $0.id == id }
            for _ in 0..<6 where !answers.isEmpty { apply(.answer(0)) }
            let parts = got.filter { $0.id == id }
            var keeper = link.keeper
            var resendable = 0
            if case .parts(let again) = keeper.ledger.resend(id: id, after: -1, at: 0) { resendable = again.count }
            return Fresh(taken: taken, parts: parts.map(\.textChunk), voiced: !parts.isEmpty && parts.allSatisfy { $0.audioChunk?.isEmpty == false },
                         keptOnDisk: disk.contains(id), resendable: resendable)
        }

        static let reference = freshReference()

        static func freshReference() -> Fresh? {
            let folder = Round52KeptReplyTests.folder()
            defer { try? FileManager.default.removeItem(at: folder) }
            return World(folder: folder).freshTurn()
        }
    }

    // MARK: - running a script

    static func run(_ steps: [Step], length: Int? = nil) -> (World, Failure?) {
        let folder = Round52KeptReplyTests.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let world = World(folder: folder)
        for step in steps {
            world.apply(step)
            if world.failure != nil { return (world, world.failure) }
        }
        world.settle()
        return (world, world.failure)
    }

    /// Steps dropped one at a time while the same check still fails.
    static func shrink(_ steps: [Step], check: String) -> [Step] {
        var shortest = steps
        var dropped = true
        while dropped {
            dropped = false
            for i in shortest.indices {
                var fewer = shortest
                fewer.remove(at: i)
                if run(fewer).1?.check == check {
                    shortest = fewer
                    dropped = true
                    break
                }
            }
        }
        return shortest
    }

    struct SplitMix: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    static func script(seed: UInt64, length: Int) -> [Step] {
        var rng = SplitMix(state: seed)
        let weighted: [(Int, (inout SplitMix) -> Step)] = [
            (6, { .talk(chunks: Int.random(in: 1...5, using: &$0)) }),
            (4, { .text(crisis: Int.random(in: 0..<3, using: &$0) == 0) }),
            (40, { .arrive(Int.random(in: 0..<8, using: &$0)) }),
            (2, { .lose(Int.random(in: 0..<8, using: &$0)) }),
            (2, { .swap(Int.random(in: 0..<8, using: &$0)) }),
            (2, { .again(Int.random(in: 0..<8, using: &$0)) }),
            (2, { .stop(Int.random(in: 0..<8, using: &$0)) }),
            (8, { .tick(Int.random(in: 1...12, using: &$0)) }),
            (20, { .answer(Int.random(in: 0..<4, using: &$0)) }),
            (2, { _ in .wipe }),
            (8, { .wipeStep(Int.random(in: 0..<3, using: &$0)) }),
            (2, { .fail(Int.random(in: 0..<3, using: &$0)) }),
            (2, { .away(Bool.random(using: &$0)) }),
            (2, { .resend(Int.random(in: 0..<8, using: &$0)) }),
            (2, { .confirm(Int.random(in: 0..<8, using: &$0)) }),
            (1, { _ in .relaunch }),
        ]
        let total = weighted.reduce(0) { $0 + $1.0 }
        return (0..<length).map { _ in
            var roll = Int.random(in: 0..<total, using: &rng)
            for (weight, make) in weighted {
                if roll < weight { return make(&rng) }
                roll -= weight
            }
            return .arrive(0)
        }
    }

    static func seedCount() -> Int {
        ProcessInfo.processInfo.environment["AMIKA_INTERLEAVINGS"].flatMap(Int.init) ?? gateSeeds
    }

    // MARK: - scripted: the reviewer's interleavings, rounds 32 to 53

    static func passes(_ name: String, _ steps: [Step]) -> World {
        let (world, failure) = run(steps)
        #expect(failure == nil, "\(name): \(failure.map(String.init(describing:)) ?? "")")
        return world
    }

    static let wholeWipe: [Step] = [.wipe, .wipeStep(0), .wipeStep(0), .wipeStep(0), .wipeStep(0)]
    static let herReply = [firstPart, lastPart]

    @Test func r13a_aTalkFromBeforeTheWipeArrivingAfterItGetsTheLateLine() {
        let world = Self.passes("13-a, 48-2", [.talk(chunks: 2)] + Self.wholeWipe + [.arrive(0), .arrive(0), .arrive(0)])
        #expect(world.texts(0) == [DeleteAll.Busy.lateLine])
    }

    @Test func r46_1_aTalkWhileTheWipeRunsGetsTheLineAtItsLastChunk() {
        let world = Self.passes("42-1, 46-1", [.wipe, .talk(chunks: 3), .arrive(0), .arrive(0), .arrive(0), .arrive(0)])
        #expect(world.texts(0).first == DeleteAll.Busy.line)
    }

    // MARK: sha 2, the lead's two finds. Checked by taking each fix out of the door: every find1 run below fails then,
    // and so does find2_aChunkFromBeforeTheWipeArrivingAfterItLeavesAtTheAge. Seed 5eed04f6 and the triage's short (e)
    // script are pinned as asked, but pass without the find 2 fix now that the harness polls at every 0.5 s tick.

    @Test func find1_seed5eed0a1cPasses() {
        _ = Self.passes("find 1, seed 5eed0a1c", Self.script(seed: 0x5EED_0A1C, length: Self.scriptLength))
    }

    @Test func find1_aTalkDuringTheWipeWhoseLastChunkIsLostGetsTheLineWithinTheClock() {
        // The triage's shortest script for (a): before the fix the Watch heard nothing and showed Retry at 40 s.
        let world = Self.passes("find 1", [.wipe, .wipeStep(1), .wipeStep(0), .wipeStep(1), .talk(chunks: 1), .arrive(5), .lose(3)])
        // The run ends while the clock runs here, so the line is the late one ("came in while everything was being
        // deleted"); it is the Busy line when the clock runs out first.
        #expect(world.got.filter { $0.id == world.turns[0].id }.count == 1, "one line, and nothing else")
        #expect(world.got.filter { $0.id == world.turns[0].id }.allSatisfy(World.isFixedLine))
        let id = world.turns[0].id
        #expect(world.refusals[id] == 1)
        if let at = world.refusedAt[id], let last = world.lastHeard[id] {
            #expect(at - last <= ChunkAssembler.startTimeout + 0.5, "within the 5 s clock and one 0.5 s tick")
        }
    }

    @Test func find1_theLineGoesEvenWhenTheWipeEndsFirstAndALateChunkGetsNothing() {
        let world = Self.passes("find 1", [.wipe, .talk(chunks: 3), .arrive(0), .arrive(0), .lose(0)] + Self.wholeWipe
            + [.tick(12), .again(0), .arrive(0)])
        #expect(world.texts(0).count == 1)
    }

    @Test func find1_whileTheWipeStillRunsTheLineIsTheBusyLine() {
        let world = Self.passes("find 1", [.wipe, .talk(chunks: 3), .arrive(0), .arrive(0), .lose(0), .tick(12)])
        #expect(world.texts(0) == [DeleteAll.Busy.line])
    }

    @Test func find1_aSecondRunDoesNotGiveATalkFromTheFirstASecondLine() {
        // Found while building sha 2 (seed 5eed011a): the Talk was refused by its clock, then a run that began later
        // made its last chunk "said before" that run, and it was answered again with the late line.
        let world = Self.passes("find 1", [.wipe, .wipeStep(2), .wipeStep(1), .talk(chunks: 4), .wipeStep(1), .arrive(6), .wipeStep(0), .wipe])
        #expect(world.texts(0).count == 1)
    }

    @Test func r59_1_aResendAfterTheWipeBeganBeforeWipeAssemblersGetsOneLine() {
        // The last chunk came, the middle one was lost; Delete All began; the iPhone asked and the Watch's resend
        // (stamped with its send time, 59-2) arrived before wipeThisPhone reached wipeAssemblers.
        let world = Self.passes("59-1", [.talk(chunks: 3), .arrive(0), .arrive(0), .lose(0), .arrive(0), .wipe,
                                         .tick(6), .arrive(0), .wipeStep(0), .wipeStep(0), .tick(12)])
        #expect(world.got.filter { $0.id == world.turns[0].id }.count == 1)
    }

    @Test func r63_1_aResendAfterTheWipeEndedGetsTheLateLineAndIsNotTaken() {
        // A Talk from before the wipe: chunk 0 came, chunk 1 was lost, the last one too. The iPhone asked for chunk 1
        // during the wipe; the Watch's resend (stamped after the wipe began) lands after the wipe ended. Before 63-1
        // the door had forgotten the dropped id and took it; an answer began for audio said before Delete All.
        let world = Self.passes("63-1", [.talk(chunks: 3), .arrive(0), .arrive(0), .lose(0), .wipe, .tick(2), .lose(0),
                                         .wipeStep(0), .wipeStep(0), .wipeStep(0), .wipeStep(0), .arrive(0), .tick(20)])
        #expect(!world.handedOut.contains(world.turns[0].id), "nothing of it handed out to be answered")
        #expect(world.texts(0) == [DeleteAll.Busy.lateLine] || world.texts(0).isEmpty, "at most its late line")
        #expect(world.door.assemblers.isEmpty)
    }

    @Test func r63_1_theDroppedTalksLastChunkAfterTheWipeEndedGetsTheLateLineOnce() {
        let world = Self.passes("63-1, 49-3", [.talk(chunks: 3), .arrive(0), .arrive(0), .lose(0), .wipe, .tick(2),
                                               .wipeStep(0), .wipeStep(0), .wipeStep(0), .wipeStep(0), .arrive(0), .arrive(0)])
        #expect(world.texts(0) == [DeleteAll.Busy.lateLine])
    }

    @Test func find2_seed5eed04f6Passes() {
        _ = Self.passes("find 2, seed 5eed04f6", Self.script(seed: 0x5EED_04F6, length: Self.scriptLength))
    }

    @Test func find2_aChunkFromBeforeTheWipeLeavesDroppedTalksOnceItIsOld() {
        // The triage's shortest script for (e at rest), from the harness that ran the timer only on a tick step.
        let world = Self.passes("find 2", [.talk(chunks: 3), .arrive(0), .arrive(0), .lose(4), .lose(4), .tick(11), .wipe])
        #expect(world.door.dropped.isEmpty)
    }

    @Test func find2_aChunkFromBeforeTheWipeArrivingAfterItLeavesAtTheAge() {
        // talk_start and chunk 0 before the wipe, chunk 1 after it ends, the last chunk lost: the id goes back into
        // droppedTalks and nothing else takes it out.
        let world = Self.passes("find 2", [.talk(chunks: 3), .arrive(0), .arrive(0)] + Self.wholeWipe + [.arrive(0), .lose(0)])
        #expect(world.door.dropped.isEmpty)
    }

    @Test func r13c_aStopOfATurnFromBeforeTheWipeCutsNothing() {
        let world = Self.passes("13-c", [.talk(chunks: 2), .arrive(0), .arrive(0), .arrive(0)] + Self.wholeWipe + [.stop(0), .arrive(0)])
        #expect(world.texts(0).isEmpty, "her answer was fenced; the Watch's own wipe ended the turn")
    }

    @Test func r36_1_aWipeDuringHerAnswersAwaitSendsNothing() {
        let world = Self.passes("36-1", [.text(crisis: false), .arrive(0), .answer(0), .wipe, .wipeStep(0), .answer(0)])
        #expect(world.texts(0).isEmpty)
    }

    @Test func r42_1_aLaunchThatFinishesAKilledWipeRefusesFirst() {
        let world = Self.passes("42-1", [.wipe, .relaunch, .text(crisis: false), .arrive(0)])
        #expect(world.texts(0).first == DeleteAll.Busy.line)
    }

    @Test func r46_1_crisisWordsDuringTheWipeGetTheLineAndTheCard() {
        let world = Self.passes("46-1", [.wipe, .text(crisis: true), .arrive(0)])
        #expect(world.texts(0).first == DeleteAll.Busy.line)
        #expect(world.got.first?.care != nil)
    }

    @Test func r46_2_overlappingRunsEndOnlyWithTheLast() {
        let world = Self.passes("46-2", [.wipe] + Self.wholeWipe + [.text(crisis: false), .arrive(0)])
        #expect(world.texts(0).first == DeleteAll.Busy.line, "the first run still runs")
    }

    @Test func r48_1_aCardStaysForEveryLaterRefusedLine() {
        let (world, failure) = Self.run([.wipe, .text(crisis: true), .arrive(0), .text(crisis: false), .arrive(0)])
        #expect(failure == nil)
        #expect(world.texts(1).first == DeleteAll.Busy.line)
    }

    @Test func r48_2_aLineTypedBeforeTheWipeArrivingAfterItGetsTheLateLineAndTheCard() {
        let world = Self.passes("48-2", [.text(crisis: true)] + Self.wholeWipe + [.arrive(0)])
        #expect(world.texts(0).first == DeleteAll.Busy.lateLine)
        #expect(world.got.first?.care != nil)
    }

    @Test func r48_2_aSecondRunDoesNotMakeALineTypedInTheFirstOneBefore() {
        let world = Self.passes("48-2", [.wipe, .text(crisis: false), .wipe, .wipeStep(0), .wipeStep(0), .wipeStep(0), .wipeStep(0),
                                         .wipeStep(0), .wipeStep(0), .wipeStep(0), .wipeStep(0), .arrive(0)])
        #expect(world.texts(0) == Self.herReply, "typed after the first run began, arriving after both: a turn")
    }

    @Test func r48_3_aTurnTakenEndsTheNotice() {
        let world = Self.passes("48-3", [.wipe, .text(crisis: true), .arrive(0), .wipeStep(0), .wipeStep(0), .wipeStep(0), .wipeStep(0),
                                         .text(crisis: false), .arrive(0), .answer(0)])
        #expect(world.notice.isEmpty)
    }

    @Test func r49_3_aTalkWhoseLastChunkCameBeforeTheWipeGetsTheLateLineOnce() {
        let world = Self.passes("49-3", [.talk(chunks: 3), .arrive(0), .lose(0), .arrive(0), .arrive(0), .wipe, .wipeStep(0), .wipeStep(0)])
        #expect(world.texts(0) == [DeleteAll.Busy.lateLine])
    }

    @Test func r49_3_theDroppedTalksGoWhenTheLastRunEnds() {
        let world = Self.passes("49-3", [.talk(chunks: 2), .wipe, .arrive(0), .wipeStep(0), .wipeStep(0), .wipeStep(0), .wipeStep(0)])
        #expect(world.door.dropped.isEmpty)
        #expect(world.texts(0) == [DeleteAll.Busy.lateLine])
    }

    @Test func r51_4_aFixedLineIsKeptInMemoryOnly() {
        let (world, failure) = Self.run([.text(crisis: false), .arrive(0), .answer(0), .answer(0), .answer(0), .wipe, .text(crisis: false), .arrive(0)])
        #expect(failure == nil)
        #expect(!world.disk.contains("turn-0001"))
    }

    @Test func r52_aWholeDeleteAllLeavesNoKeptReplyAndNoTurnId() {
        let world = Self.passes("52", [.text(crisis: false), .arrive(0), .answer(0), .answer(0), .answer(0)] + Self.wholeWipe)
        #expect(!world.disk.contains("turn-"))
    }

    @Test func r53C_aFailedFixedLineComesAgainWhenTheWatchAsks() {
        let world = Self.passes("53-C", [.talk(chunks: 3), .arrive(0), .arrive(0), .wipe, .wipeStep(0), .fail(0), .arrive(0), .arrive(0), .resend(0)])
        #expect(world.texts(0).contains(DeleteAll.Busy.line))
        #expect(world.got.filter { $0.id == "turn-0000" }.allSatisfy(World.isFixedLine))
    }

    @Test func r53C_theOldTurnsOwnPartsNeverPass() {
        let world = Self.passes("53-C", [.text(crisis: false), .arrive(0), .answer(0), .answer(0), .answer(0), .wipe, .wipeStep(0), .resend(0)])
        #expect(world.texts(0) == [Self.firstPart], "only what went before the wipe")
    }

    // MARK: - seeded

    @Test func seededInterleavings() {
        let count = Self.seedCount()
        print("WatchTurnInterleaving: \(count) seeds from \(String(Self.firstSeed, radix: 16)), \(Self.scriptLength) steps each")
        var classes: [String: [UInt64]] = [:]
        for i in 0..<count {
            let seed = Self.firstSeed + UInt64(i)
            let steps = Self.script(seed: seed, length: Self.scriptLength)
            guard let failure = Self.run(steps).1 else { continue }
            classes[failure.check, default: []].append(seed)
            if classes[failure.check]!.count == 1 {
                let shortest = Self.shrink(steps, check: failure.check)
                let again = Self.run(shortest).1.map(String.init(describing:)) ?? ""
                Issue.record("seed \(String(seed, radix: 16)) \(failure); shortest script [\(shortest.map(\.description).joined(separator: ", "))] \(again)")
            }
        }
        for (check, seeds) in classes.sorted(by: { $0.key < $1.key }) {
            print("WatchTurnInterleaving: (\(check)) \(seeds.count) of \(count) seeds, first \(String(seeds[0], radix: 16))")
        }
    }

    @Test func tenThousandStepsStayBounded() {
        let steps = Self.script(seed: 0xB0_0000, length: 10_000)
        let (world, failure) = Self.run(steps)
        #expect(failure == nil, "seed b00000: \(failure.map(String.init(describing:)) ?? "")")
        print("WatchTurnInterleaving: 10,000 steps, largest \(world.largest.sorted { $0.key < $1.key })")
        for (name, size) in world.largest {
            #expect(size <= 64, "(h) \(name) reached \(size)")
        }
    }
}
