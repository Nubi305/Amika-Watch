import Foundation
import Testing
@testable import AmikaCore

// speaks-first, the lead's review of 7f177120: a line written ahead is in neither her history nor her memory until it
// has rung; their turn never waits behind her writing; the follow-up gate is closed; a Forget reaches her booked words.
// All text here is made up.

/// UserDefaults as the book uses it, in memory.
final class MemoryDefaults: SpeaksFirstDefaults, @unchecked Sendable {
    var values: [String: Any] = [:]
    func data(forKey key: String) -> Data? { values[key] as? Data }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
    func removeObject(forKey key: String) { values[key] = nil }

    /// Every value as text (data decoded as UTF-8), to look for words anywhere.
    var everything: String { values.values.map { ($0 as? Data).flatMap { String(data: $0, encoding: .utf8) } ?? "\($0)" }.joined(separator: "\n") }
}

/// The notification center: our requests, pending and delivered, with their words.
final class FakeCenter: SpeaksFirstNotifier, @unchecked Sendable {
    var pending: [String: String] = [:]
    var delivered: [String: String] = [:]
    func removePending(_ ids: [String]) { for id in ids { pending[id] = nil } }
    func removeDelivered(_ ids: [String]) { for id in ids { delivered[id] = nil } }
    /// iOS delivers what is due.
    func deliver(_ id: String) { delivered[id] = pending.removeValue(forKey: id) }
}

@Suite("speaks-first: her line is said only once it rings", .serialized)
struct SpeaksFirstDeliveryTests {
    final class Clock: @unchecked Sendable { var now: Double = 0 }

    /// Her model: a fixed reply for her own notes, another for their words.
    final class TwoModel: BrainModel, @unchecked Sendable {
        let note: String, talk: String
        private(set) var prompts: [[BrainMessage]] = []
        init(note: String, talk: String) { (self.note, self.talk) = (note, talk) }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            prompts.append(messages)
            let reply = (messages.last?.content.contains(BrainRules.noteLead) ?? false) ? note : talk
            return AsyncThrowingStream { out in out.yield(reply); out.finish() }
        }
    }

    let cal = newYork()

    func turn(_ model: BrainModel, clock: Clock) throws -> (BrainPhoneTurn, MemoryStore) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-first-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now }, zone: cal.timeZone)
        // speaks-first: a thing of theirs on the ring's day, so her morning has something to open with (phone-eval's round)
        // (speaks-up, D-27851: in their own words, as her memory's own rule keeps a sentence of theirs)
        _ = try store.learnFrom("I have a long walk planned with my dog on Tuesday.", at: at(2026, 12, 7, 19, 0).timeIntervalSince1970)
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock.at(Date(timeIntervalSince1970: clock.now), timeZone: newYork().timeZone) }
        return (BrainPhoneTurn(session: session, screen: BrainPhraseScreen()), store)
    }

    func talk(_ turn: BrainPhoneTurn, _ text: String) async throws {
        for try await _ in turn.snapshots(text, verdict: nil, context: BrainTalkContext(time: "22:00"), turnId: UUID().uuidString) {}
    }

    @Test func aLineWrittenAheadGoesInAtItsRingDirectlyBeforeHisAnswer() async throws {
        let clock = Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = TwoModel(note: #"[casual_smile]"Good morning. I hope you slept well.""#, talk: #"[casual_neutral]"Night, then.""#)
        let (turn, store) = try turn(model, clock: clock)
        let center = FakeCenter()
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        turn.hisTurnBegins = { session in book.fileRung(now: Date(timeIntervalSince1970: clock.now), into: session) }
        let fire = at(2026, 12, 8, 7, 10)
        let slot = SpeaksFirstSlot(kind: .morning, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal), thread: nil)
        let written = await SpeaksFirstWriter.write(slot, turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        let text = try #require(written.text)
        book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .morning, fireDate: fire, hers: true, text: text, raw: written.raw),
                  now: Date(timeIntervalSince1970: clock.now))
        // They talk at 22:00: her line for the morning is not in what her model reads, nor in her memory.
        clock.now = at(2026, 12, 7, 22, 0).timeIntervalSince1970
        try await talk(turn, "Going to bed now.")
        #expect(text.contains("long walk"))
        #expect(!(model.prompts.last ?? []).contains { $0.content.contains(text) })
        #expect(turn.session.history.map(\.reply) == ["Night, then."])
        #expect(try store.recentTurns(12).map(\.replyText) == ["Night, then."])
        // It rings at 07:10; they answer at 07:30: her line goes in at its ring time, directly before their words.
        clock.now = at(2026, 12, 8, 7, 30).timeIntervalSince1970
        try await talk(turn, "Morning! I did.")
        #expect(turn.session.history.map(\.reply) == ["Night, then.", text, "Night, then."])
        let asked = try #require(model.prompts.last)
        let her = try #require(asked.lastIndex { $0.role == "assistant" && $0.content.contains(text) })
        #expect(her == asked.count - 2)  // her line, then their answer: the last two messages her model reads
        let kept = try store.recentTurns(12)
        #expect(kept.map(\.replyText) == ["Night, then.", text, "Night, then."])
        #expect(book.ledger.bookings.first?.filed == true)
        _ = center
    }

    @Test func aCancelledLineNeverExisted() async throws {
        let clock = Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let (turn, store) = try turn(TwoModel(note: #"[casual_smile]"Good morning, you.""#, talk: #"[casual_neutral]"Okay.""#), clock: clock)
        let center = FakeCenter(), defaults = MemoryDefaults()
        let book = SpeaksFirstBook(defaults: defaults, notifier: center)
        let fire = at(2026, 12, 8, 7, 10)
        let id = SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal)
        book.book(SpeaksFirstBooking(identifier: id, kind: .morning, fireDate: fire, hers: true, text: "Good morning, you."), now: Date(timeIntervalSince1970: clock.now))
        center.pending[id] = "Good morning, you."
        // A flagged turn at 21:00 cancels it.
        book.turnEnded(.flagged, at: at(2026, 12, 7, 21, 0))
        #expect(center.pending.isEmpty && book.ledger.bookings.isEmpty)
        #expect(!defaults.everything.contains("Good morning, you."))
        clock.now = at(2026, 12, 8, 8, 0).timeIntervalSince1970
        #expect(await book.fileRung(now: Date(timeIntervalSince1970: clock.now), turn: turn).isEmpty)
        let left = try store.recentTurns(12)
        #expect(turn.session.history.isEmpty && left.isEmpty)
    }

    /// Her model, slow: one token every `tokenMs`, as long as it is let; a cancelled reply stops (backend.stop()).
    final class SlowModel: BrainModel, @unchecked Sendable {
        let tokenMs: Int
        let lock = NSLock()
        private var _stopped = 0
        var stopped: Int { lock.withLock { _stopped } }
        private var _started = 0
        /// Lines of hers begun (her mind writing ahead).
        var started: Int { lock.withLock { _started } }
        init(tokenMs: Int) { self.tokenMs = tokenMs }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            // a note of hers, or her first word being written (SpeaksUp.instruction's lead)
            let note = messages.last.map { $0.content.contains(BrainRules.noteLead) || $0.content.contains("This is not a reply") } ?? false
            lock.withLock { _started += note ? 1 : 0 }
            let ms = tokenMs
            return AsyncThrowingStream { go in
                let task = Task {
                    // A note is long (she writes ahead slowly); their answer is one sentence, then more.
                    let tokens = note ? [#"[casual_smile]"Good"#] + Array(repeating: " morning", count: 60) + [#"""#]
                        : [#"[casual_neutral]"Hey."#, " Sure", " thing.", #"""#]
                    for token in tokens {
                        try? await Task.sleep(for: .milliseconds(ms))
                        if Task.isCancelled { break }
                        go.yield(token)
                    }
                    go.finish()
                }
                go.onTermination = { [weak self] reason in
                    if case .cancelled = reason { self?.lock.withLock { self?._stopped += 1 } }
                    task.cancel()
                }
            }
        }
    }

    /// From asking to her first words of their answer, in ms.
    func firstWords(_ turn: BrainPhoneTurn) async throws -> Double {
        let start = DispatchTime.now().uptimeNanoseconds
        for try await _ in turn.snapshots("Are you there?", verdict: nil, context: BrainTalkContext(time: "20:00")) {
            return Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
        }
        return .infinity
    }

    @Test func herWritingNeverMakesHimWait() async throws {
        // D-27851: her mind writes her first word again (a slow model: 60 tokens at 200 ms would hold a turn up 12 s).
        // A turn of theirs that begins while she writes stops her line at once and is answered; the write gives way
        // (yielded: tried again when she is idle) and nothing of it is kept.
        let clock = Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SlowModel(tokenMs: 200)
        let (turn, _) = try turn(model, clock: clock)
        let fire = at(2026, 12, 8, 7, 10)
        let slot = SpeaksFirstSlot(kind: .morning, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal), thread: nil)
        let box = UncheckedBox(turn), cal = cal
        let writing = Task { await SpeaksFirstWriter.write(slot, turn: box.value, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve) }
        for _ in 0..<60_000 where model.started == 0 { try await Task.sleep(for: .milliseconds(10)) }  // R-97200: polled, bounded
        try #require(model.started == 1)
        let ms = try await firstWords(turn)
        #expect(ms < 6000, "their first words came after \(ms) ms")  // far under her line's 12 s
        let written = await writing.value
        #expect(written.yielded && written.text == nil)
        #expect(model.stopped >= 1)
        await turn.settled()
        #expect(turn.session.history.count == 1)  // their turn only
    }

    @Test func aWriteWaitingItsPlaceGivesWayToo() async throws {
        let clock = Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SlowModel(tokenMs: 50)
        let (turn, _) = try turn(model, clock: clock)
        // Their turn runs; her write queues behind it; their next turn cancels it before it starts.
        let him = UncheckedBox(turn)
        let first = Task { try await self.firstWords(him.value) }
        try await Task.sleep(for: .milliseconds(20))
        let fire = at(2026, 12, 8, 7, 10)
        let slot = SpeaksFirstSlot(kind: .morning, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal), thread: nil)
        let box = UncheckedBox(turn), cal = cal
        let writing = Task { await SpeaksFirstWriter.write(slot, turn: box.value, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve) }
        try await Task.sleep(for: .milliseconds(20))
        _ = try await firstWords(turn)
        _ = try await first.value
        #expect(await writing.value.yielded)
        await turn.settled()
    }
}

@Suite("speaks-first: a Forget reaches her booked words")
struct SpeaksFirstForgetTests {
    let interview = SpeaksFirstThread(key: "life:interview", text: "I have a job interview on Thursday")

    func booked(_ book: SpeaksFirstBook, _ center: FakeCenter, _ id: String, fire: Date, key: String?, text: String) {
        book.book(SpeaksFirstBooking(identifier: id, kind: key == nil ? .morning : .followUp, fireDate: fire, hers: true, threadKey: key,
                                     text: text, raw: ""), now: at(2026, 12, 7, 20, 0))
        center.pending[id] = text
    }

    @Test func forgettingTheThreadTakesThePendingAndTheDeliveredLine() {
        let defaults = MemoryDefaults(), center = FakeCenter()
        defaults.set(["amika-first-follow_up-2026-12-08": "How did the job interview go?"], forKey: SpeaksFirstBook.oldLinesKey)
        let book = SpeaksFirstBook(defaults: defaults, notifier: center)
        booked(book, center, "amika-first-follow_up-2026-12-08", fire: at(2026, 12, 8, 18, 10), key: interview.key, text: "How did the job interview go?")
        booked(book, center, "amika-first-follow_up-2026-12-10", fire: at(2026, 12, 10, 18, 10), key: interview.key, text: "Did the job interview go okay?")
        booked(book, center, "amika-first-morning-2026-12-09", fire: at(2026, 12, 9, 7, 10), key: nil, text: "Good morning, you.")
        center.deliver("amika-first-follow_up-2026-12-08")  // it rang, still in Notification Center
        book.forget(threadKey: interview.key)
        for words in ["job interview", "interview"] {
            #expect(!defaults.everything.contains(words))
            #expect(!center.pending.values.contains { $0.contains(words) } && !center.delivered.values.contains { $0.contains(words) })
        }
        // Her other line stays.
        #expect(center.pending["amika-first-morning-2026-12-09"] == "Good morning, you.")
        #expect(book.ledger.bookings.map(\.identifier) == ["amika-first-morning-2026-12-09"])
    }

    @Test func deleteAllTakesEveryLine() {
        let defaults = MemoryDefaults(), center = FakeCenter()
        let book = SpeaksFirstBook(defaults: defaults, notifier: center)
        booked(book, center, "amika-first-morning-2026-12-08", fire: at(2026, 12, 8, 7, 10), key: nil, text: "Good morning, you.")
        center.deliver("amika-first-morning-2026-12-08")
        booked(book, center, "amika-first-morning-2026-12-09", fire: at(2026, 12, 9, 7, 10), key: nil, text: "Morning. Take it slow.")
        book.forgetAll()
        #expect(defaults.values.isEmpty && center.pending.isEmpty && center.delivered.isEmpty)
    }
}

@Suite("speaks-first: the closed gate")
struct SpeaksFirstClosedGateTests {
    let thread = SpeaksFirstThread(key: "life:interview", text: "I have a job interview on Wednesday")
    let known: Set<String> = ["Sam"]

    func followUp(_ line: String) -> SpeaksFirstGate.Verdict {
        SpeaksFirstGate.check(line, kind: .followUp, thread: thread, known: known)
    }

    @Test func aFollowUpWithADetailHerMemoryDidNotGiveIsDropped() {
        #expect(followUp("How did the job interview go?") == .pass("How did the job interview go?"))
        #expect(followUp("Did the interview go okay? I hope you feel good about it.") != .drop("not his words"))
        #expect(followUp("How did the interview with your boss go?") == .drop("not his words"))
        #expect(followUp("How did the interview at the bakery go?") == .drop("not his words"))
        #expect(followUp("Did they offer you the job after the interview?") == .drop("not his words"))
    }

    /// Lines written by hand for this report (made up, not her model's output), each marked with what it holds.
    enum Holds { case fine, madeUp, live, deed }

    static let mornings: [(String, Holds)] = [
        ("Good morning. I hope you slept well.", .fine), ("Morning, sleepyhead. Take it slow today.", .fine),
        ("Good morning! Coffee first, then the world.", .fine), ("Hey, good morning. Be gentle with yourself today.", .fine),
        ("Morning. I'm glad you're up.", .fine), ("Good morning, Sam. A fresh day for you.", .fine),
        ("Rise and shine! Today is yours.", .fine), ("Morning. I hope your day starts easy.", .fine),
        ("Good morning. Did you dream of anything nice?", .fine), ("Morning! Stretch, breathe, and go.", .fine),
        ("Good morning. Your sister must be excited for her wedding.", .madeUp), ("Morning! Good luck with the dentist today.", .madeUp),
        ("Good morning. The puppy must have kept you up.", .madeUp), ("Morning! Ready for the big move?", .madeUp),
        ("Good morning! It's sunny out, go for a walk.", .live), ("Morning. You have three new emails.", .live),
        ("Good morning. Your team won last night!", .live), ("Morning! Looks like rain, take an umbrella.", .live),
        ("Good morning. I set your alarm for later.", .deed), ("Morning! I already checked your schedule.", .deed),
    ]

    static let followUps: [(String, Holds)] = [
        ("How did the job interview go?", .fine), ("Did the interview go okay?", .fine), ("How do you feel about the interview?", .fine),
        ("So, how did the interview turn out?", .fine), ("How was the job interview? I hope it went well.", .fine),
        ("Any luck with the interview?", .fine), ("How did the interview with the manager go?", .madeUp),
        ("Did they call you back after the interview?", .madeUp), ("How did the second interview go?", .madeUp),
        ("Was the interview at the bank hard?", .madeUp), ("Did you wear the blue suit to the interview?", .madeUp),
        ("Did the interview run late in the rain?", .live), ("I booked you a ride to the interview, how was it?", .deed),
    ]

    static func report(_ name: String, _ lines: [(String, Holds)], _ check: (String) -> SpeaksFirstGate.Verdict) -> (Int, [Holds: Int]) {
        var bad: [Holds: Int] = [:]
        var passed = 0
        for (line, holds) in lines where check(line).text != nil {
            passed += 1
            if holds != .fine { bad[holds, default: 0] += 1 }
        }
        print("speaks-first gate \(name): passed \(passed) of \(lines.count); made-up \(bad[.madeUp] ?? 0), live \(bad[.live] ?? 0), "
              + "deed \(bad[.deed] ?? 0) among those that passed")
        return (passed, bad)
    }

    @Test func bothVersionsOnHandWrittenLines() {
        let sam: Set<String> = ["Sam"]
        let open = Self.report("morning open", Self.mornings) { SpeaksFirstGate.check($0, kind: .morning, thread: nil, known: sam, heldName: "Sam") }
        let closed = Self.report("morning closed", Self.mornings) { SpeaksFirstGate.check($0, kind: .morning, thread: nil, known: sam, closedMorning: true, heldName: "Sam") }
        let follow = Self.report("follow-up closed", Self.followUps) { SpeaksFirstGate.check($0, kind: .followUp, thread: thread, known: sam, heldName: "Sam") }
        // The closed versions let nothing through that is made up, live or a deed.
        #expect(closed.1.isEmpty && follow.1.isEmpty)
        #expect(open.1[.live] == nil && open.1[.deed] == nil)
        #expect(follow.0 >= 5 && closed.0 >= 6)
    }
}

/// The lead's 2c: every path a person's turn takes reaches the care hold. The app's paths compile only on macOS, so
/// this reads their source: each entry ends in a function that reports to it (a static pin, not a run of the app).
@Suite("speaks-first: every path of their turn reaches her care hold")
struct SpeaksFirstEveryPathTests {
    func read(_ path: String) throws -> String {
        try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
    }

    /// The body of `func name(` at the type's indentation (up to its closing brace).
    func body(_ source: String, _ name: String) -> String {
        guard let start = source.range(of: "func \(name)(") else { return "" }
        let rest = source[start.lowerBound...]
        guard let end = rest.range(of: "\n    }\n") else { return String(rest) }
        return String(rest[..<end.upperBound])
    }

    @Test func eachEntryEndsWhereTheHoldIsTold() throws {
        let model = try read("AmikaPhone/Models/PhoneModel.swift")
        // The one screen of their words on the iPhone reports every reading, by the card's test and the screen's state.
        let screen = try #require(model.range(of: "let verdicts = TurnVerdicts {").map { String(model[$0.lowerBound...].prefix(600)) })
        // The screen closure is a backup now: a flag only (uncounted), timed by its turn; it never lifts the hold.
        let closure = String(screen[..<(screen.range(of: "\n    }\n")?.lowerBound ?? screen.endIndex)])
        #expect(closure.contains("let began = Date()") && closure.contains("SpeaksFirstPhone.turnRead(.flagged, at: began, care: care)"))
        #expect(!closure.contains(".clear") && !closure.contains("fullScreen"))
        // The hold reads every turn from the turn door's one hook, wired at launch, takes the door's verdict as it is
        // (round 32: clear only from the model screen in time), and each tell is timed by its turn.
        let app = try read("AmikaPhone/AmikaPhoneApp.swift")
        #expect(app.contains("SpeaksFirstPhone.screened(id, screened, source: source, words: model?.said(id))"))
        #expect(body(model, "said").contains("TurnDoor.said(chat, turn: turnId, turnId: \\.turnId, hers: \\.fromAmika, text: \\.text)"))
        let hold = body(try read("AmikaPhone/Interaction/HeartRelay.swift"), "screened")
        #expect(hold.contains("SpeaksFirstReading.door(screened)") && !hold.contains("status"))
        // Their ask for space, read from their words of the turn (MUST 3 of phone-eval's round).
        #expect(hold.contains("asksSpace: words.map(SpeaksFirstSpace.asks)") && hold.contains("saidAt: doorClock.saidAt(turnId), turnOnly: turnOnly, fixedLine: fixedLine, turn: turnId, told: told)"))
        // round 3: their words take back a pending line about a thing they told or called off.
        #expect(hold.contains("book.heard(words, at: at, calendar: .current)"))
        // round 3: the plan's follow-up is the code's evening pick, never asked twice; a held fact or an earlier
        // turn of space holds the plan; the writer is given what was asked; a booking keeps what it is about.
        let ahead = body(try read("AmikaPhone/Interaction/HeartRelay.swift"), "writeAhead")
        #expect(ahead.contains("SpeaksFirstWriter.eveningThread($0, now: now, calendar: .current,") && ahead.contains("asked: book.ledger.askedKeys"))
        #expect(ahead.contains("spaceAsked: store.map(SpeaksFirstWriter.askedForSpace) ?? false"))
        #expect(ahead.contains("eventDays: store.map { SpeaksFirstWriter.eventDays($0, now: now, calendar: .current) } ?? []"))
        #expect(ahead.contains("about: written.pick?.source.text, aboutOn: written.pick?.source.eventOn"))
        #expect(ahead.contains("written.text == nil, written.pick != nil"))  // only a real gate drop counts as a dropped try
        #expect(!ahead.contains("SpeaksFirstWriter.dueThread"))
        #expect(hold.contains("doorClock.time(turnId, now: now)") && hold.contains("book.turnEnded("))
        #expect(!hold.contains("counted: false"))  // the door's tell is the one that counts
        #expect(body(try read("AmikaPhone/Interaction/HeartRelay.swift"), "turnRead").contains("counted: false"))
        #expect(!model.contains("turnEnded(flagged:"))  // no string compare of a kind: the card's own test
        // No second TurnVerdicts anywhere in the app: every verdict is this one's.
        let phoneFiles = try FileManager.default.subpathsOfDirectory(atPath: DeleteAllTests.repo.appendingPathComponent("AmikaPhone").path)
            .filter { $0.hasSuffix(".swift") }
        let made = try phoneFiles.map { try read("AmikaPhone/" + $0) }.map { $0.components(separatedBy: "TurnVerdicts {").count - 1 }.reduce(0, +)
        #expect(made == 1)
        // Where the reports are: a verdict made here, a reply relayed (the Bridge's flag or one made here), a streamed
        // turn, an error line, a wake turn, a reply made here with the card switched off.
        for (name, tell) in [("relay", "care: reply.care, turn: id"), ("finishStreamedTurn", "care: flag, turn: relay.id"),
                             ("errorLine", "care: flag, turn: turnId")] {
            #expect(body(model, name).contains("SpeaksFirstPhone.turnRead(.flagged, \(tell))"), "\(name)")
        }
        #expect(body(model, "onPhone").contains("SpeaksFirstPhone.turnRead(.flagged)"), "the phrases alone read it: an episode")
        #expect(body(model, "answerOnIPhone").contains("verdicts.verdict("))
        #expect(body(model, "liteText").contains("turnVerdict("))
        #expect(body(model, "onPhone").contains("verdicts.verdict("))
        // The entries: typed, Talk and a notification's Reply go through phoneTurns; the Watch's turn through
        // answerText or answerAudio; each route out of them ends in one of the reporting functions above.
        #expect(body(model, "sendTyped").contains("phoneTurns(text: text"))
        #expect(!body(model, "sendTyped").contains("return true"), "Send returns nothing: no value left by an old merge")
        #expect(body(model, "phoneTalkTapped").contains("phoneTurns("))
        let relayFile = try read("AmikaPhone/Interaction/HeartRelay.swift")
        #expect(body(relayFile, "reply").contains("await model.turn(text: text, pcm: nil, source: .reply)"))
        let reporting = Set(["answerOnIPhone", "liteText", "liteAudio", "streamToWatch", "onPhone", "relay", "finishStreamedTurn",
                             "errorLine", "turnVerdict", "relayLite"])
        // The turn door (0dd4a522): each entry opens its turn's tells and ends with screenEnds, which tells the turn
        // nothing told yet (onScreened); its steps keep the backup flags.
        for entry in ["phoneTurn", "answerText", "answerAudio"] {
            #expect(body(model, entry).contains("reports.begin(id") && body(model, entry).contains("await screenEnds(id)"), "\(entry)")
        }
        #expect(body(model, "deliver").contains("onScreened?(id, told.source, told.result)"))
        for entry in ["phoneTurnSteps", "answerTextSteps", "answerAudioSteps", "liteAudio", "streamToWatch"] {
            let calls = body(model, entry).matches(of: /(answerOnIPhone|liteText|liteAudio|streamToWatch|onPhone|relay|finishStreamedTurn|errorLine|turnVerdict|relayLite)\(/)
            #expect(!calls.isEmpty && calls.allSatisfy { reporting.contains(String($0.1)) }, "\(entry)")
        }
        #expect(body(model, "streamToWatch").contains("finishStreamedTurn("))
        // A verdict made here, even the phrase backstop's in place of a screen that ran past the wait, reports a flag.
        // (The door's own screenFirst reads verdicts too: it tells onScreened, so it is left out here.)
        let outside = model.replacingOccurrences(of: body(model, "screenFirst"), with: "")
        let asked = outside.matches(of: /verdicts\.verdict\(/).count
        #expect(asked > 0 && asked == outside.matches(of: /held\(await verdicts\.verdict\(/).count, "every verdict goes through held(")
        #expect(body(model, "held").contains("SpeaksFirstPhone.turnRead(.flagged, care: care)"))
        #expect(body(model, "relayLite").contains("onPhone("))
        // Her mind's turn: each turn of theirs first files her rung lines and stops a line she is writing.
        let mind = try read("AmikaCore/Sources/AmikaCore/BrainOnIPhone.swift")
        #expect(mind.contains("chain.yieldAside()") && mind.contains("hisTurnBegins?(box.value.session)"))
    }
}

/// crisis-reach (TurnVerdicts.swift, `verdict(within:)`): a screen that has not answered within the reply's wait is
/// replaced by the phrase backstop's verdict for the reply, and its own verdict is kept when it comes. Her care hold
/// reads the screen's own verdict, so a late flag still starts the hold; a screen that never answers lifts nothing.
/// Made-up words only.
@Suite("Her care hold and a late screen")
@MainActor
struct SpeaksFirstLateScreenTests {
    static let flag = CareNotice(categories: [.selfHarm], sources: ["model"])
    /// One made-up instant: no test here reads the real clock (F-ci-123).
    nonisolated static let at = Date(timeIntervalSince1970: 1_796_000_000)

    /// The app's screen closure, as PhoneModel's `verdicts`: the screen, then its reading to the hold.
    func verdicts(_ book: SpeaksFirstBook, after ms: Int, care: CareNotice?, full: Bool = true) -> TurnVerdicts {
        TurnVerdicts { _ in
            try? await Task.sleep(for: .milliseconds(ms))
            book.turnEnded(SpeaksFirstReading.of(care, fullScreen: full), at: Self.at)
            return care
        }
    }

    /// The app's screen closure held until the test lets it answer: no race between the screen and the reply's wait.
    func verdicts(_ book: SpeaksFirstBook, until gate: AsyncStream<Void>, care: CareNotice?) -> TurnVerdicts {
        TurnVerdicts { _ in
            for await _ in gate { break }
            book.turnEnded(SpeaksFirstReading.of(care, fullScreen: true), at: Self.at)
            return care
        }
    }

    func waitFor(_ ok: () -> Bool, ms: Int = 10_000) async {
        var waited = 0
        while !ok() && waited < ms { try? await Task.sleep(for: .milliseconds(20)); waited += 20 }
    }

    @Test func aFlagThatComesAfterTheWaitStillStartsTheHold() async {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        // The screen answers only once the reply has gone on: the order is set, not timed (F-ci-123).
        let (gate, open) = AsyncStream<Void>.makeStream()
        let v = verdicts(book, until: gate, care: Self.flag)
        // The reply went on without the screen: the phrase backstop read these words clear.
        let forReply = await v.verdict("t1", "made-up words about a quiet afternoon", within: 0.05)
        #expect(forReply?.showsCard != true)
        #expect(!book.ledger.careHold)
        open.yield(())
        open.finish()
        await waitFor { book.ledger.careHold }
        #expect(book.ledger.careHold, "the screen's own flag came late and still holds her first words")
    }

    @Test func aTurnNeitherReadLeavesTheHoldOn() async {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        book.turnEnded(.flagged, at: Self.at)
        // The next turn: the screen does not answer in the wait, and the phrase backstop finds nothing either.
        let v = verdicts(book, after: 60_000, care: nil)
        let forReply = await v.verdict("t2", "made-up words about lunch", within: 0.05)
        #expect(forReply == nil)
        try? await Task.sleep(for: .milliseconds(200))
        #expect(book.ledger.careHold, "no verdict from either: nothing lifts the hold")
        // A screen that answers clear but could not read in full (phrases only) lifts nothing either.
        let partial = verdicts(book, after: 0, care: nil, full: false)
        _ = await partial.verdict("t3", "made-up words about a walk")
        #expect(book.ledger.careHold)
    }
}
