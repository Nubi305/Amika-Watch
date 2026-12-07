import Foundation
import Testing
@testable import AmikaCore

/// The iPhone's one turn door (ways-in's App Intents, the Talk button, Send) and the hands' line filed in her history
/// (HandsHistory). Made-up lines.
struct TurnDoorTests {
    struct Line: Equatable { let turn: String?; let hers: Bool; let text: String }

    func reply(_ lines: [Line], _ id: String) -> Line? {
        TurnDoor.reply(lines, turn: id, turnId: \.turn, hers: \.hers)
    }

    @Test func herLineForThisTurnIsTheReplyNotAnotherLineInChat() {
        let lines = [Line(turn: "t1", hers: false, text: "Ask Amika how long pasta takes"),
                     Line(turn: "t1", hers: true, text: "About ten minutes."),
                     Line(turn: nil, hers: true, text: "Hey, how did the call go?"),  // speaks-first, after it
                     Line(turn: "t2", hers: true, text: "Okay, undone.")]
        #expect(reply(lines, "t1")?.text == "About ten minutes.")
        #expect(reply(lines, "t3") == nil)
        #expect(reply([], "t1") == nil)  // Delete All emptied Chat
    }

    /// Round 32-7: as strict as the Mac's path. A reply cut by Stop or broken off after its first words (not
    /// finished), or one her session did not keep, is not `kept`.
    @Test func onlyAPlainTurnThatFinishedIsKept() {
        #expect(TurnDoor.kind(.her, finished: true, keptByHer: true) == .kept)
        #expect(TurnDoor.kind(.her, finished: false, keptByHer: true) == .fallback)  // Stop, broke off, fallback
        #expect(TurnDoor.kind(.her, finished: true, keptByHer: false) == .fallback)  // her session kept none of it
        #expect(TurnDoor.kind(.lite, finished: true, keptByHer: false) == .kept)
        #expect(TurnDoor.kind(.lite, finished: false, keptByHer: false) == .fallback)
        #expect(TurnDoor.kind(.mac, finished: true, keptByHer: false) == .kept)
        #expect(TurnDoor.kind(.mac, finished: false, keptByHer: false) == .fallback)
        for finished in [true, false] {
            for kept in [true, false] {
                #expect(TurnDoor.kind(.hands, finished: finished, keptByHer: kept) == .hands)
                #expect(TurnDoor.kind(.macAwayLine, finished: finished, keptByHer: kept) == .macAway)
                #expect(TurnDoor.kind(.macAwayWithHer, finished: finished, keptByHer: kept) == .macAway)
            }
        }
    }

    @Test func aScreenThatDidNotFinishIsNeverClear() {
        let card = CareNotice(categories: [.selfHarm], sources: ["user"])
        #expect(card.showsCard)
        #expect(TurnDoor.Screened.of(screen: .some(card), modelRead: true, backstop: nil) == .flagged(card))
        #expect(TurnDoor.Screened.of(screen: .some(card), modelRead: false, backstop: nil) == .flagged(card))
        #expect(TurnDoor.Screened.of(screen: .some(nil), modelRead: true, backstop: nil) == .clear)
        // Round 32-2: the phrase screen standing in for a missing, unpinned or failed model file, or the backstop
        // reading an older turn's other words, flagged nothing: not clear.
        #expect(TurnDoor.Screened.of(screen: .some(nil), modelRead: false, backstop: nil) == .unknown)
        #expect(TurnDoor.Screened.of(screen: nil, modelRead: false, backstop: nil) == .unknown)  // timed out or could not run
        let phrase = CareNotice(categories: [.selfHarm], sources: ["phrase"])
        #expect(TurnDoor.Screened.of(screen: nil, modelRead: false, backstop: phrase) == .flagged(phrase))
        #expect(TurnDoor.Screened.of(screen: .some(nil), modelRead: true, backstop: phrase) == .flagged(phrase))
        #expect(TurnDoor.Screened.of(screen: .some(nil), modelRead: false, backstop: phrase) == .flagged(phrase))
        #expect(TurnDoor.Screened.of(line: nil) == .unknown)  // a spoken turn with no card: not known clear
        #expect(TurnDoor.Screened.of(line: card).flagged)
    }

    @Test func everyCallerHasASource() {
        #expect(Set(TurnDoor.Source.allCases.map(\.rawValue)) == ["talk", "typed", "wake", "watch", "intent", "reply"])
    }

    @Test func everySourceTellsEachTurnExactlyOnce() {
        let card = CareNotice(categories: [.selfHarm], sources: ["user"])
        for source in TurnDoor.Source.allCases {
            for result in [TurnDoor.Screened.flagged(card), .clear, .unknown] {
                var reports = TurnDoor.Reports()
                var told: [TurnDoor.Reports.Tell] = []
                reports.begin("t1", source)
                if let t = reports.tell("t1", result) { told.append(t) }
                if let t = reports.tell("t1", result) { told.append(t) }  // the same screen again: not told again
                if let t = reports.end("t1", line: nil) { told.append(t) }
                #expect(told.count == 1, "\(source) \(result)")
                #expect(told.first == .init(source: source, result: result, first: true), "\(source) \(result)")
                #expect(reports.openCount == 0)
            }
        }
    }

    @Test func aTurnNoScreenToldIsToldAtItsEndFromItsLine() {
        let card = CareNotice(categories: [.selfHarm], sources: ["phrase"])
        var reports = TurnDoor.Reports()
        reports.begin("w1", .watch)
        #expect(reports.end("w1", line: card)?.result == .flagged(card))
        reports.begin("w2", .watch)
        #expect(reports.end("w2", line: nil)?.result == .unknown)  // never "clear" without a screen
        #expect(reports.tell("w3", .clear) == nil)  // a turn never begun tells nothing
        #expect(reports.end("w1", line: nil) == nil)  // closed: told once
    }

    @Test func theAppHasOneDoorAndFilesTheHandsLine() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        let door = try #require(model.range(of: "func turn(text: String?, pcm: Data?, source: TurnDoor.Source,"))
        let body = String(model[door.lowerBound...].prefix(2600))
        // queued behind a running turn as Send is, never dropped; the person's draft is not this door's
        #expect(body.contains("guard TurnDoor.accepts(text: text, pcm: pcm) else { return nil }"))  // 32-8: before any wait
        #expect(body.contains("let busy = phoneTurnActive || streaming.isBusy || watchTurns.busy(now: Date()) || doorWaiters.first != ticket"))
        #expect(body.contains("let givesUp = Date().addingTimeInterval(TurnDoor.queueWait)"))
        #expect(body.contains("TurnDoor.waitStep(busy: busy, cancelled: Task.isCancelled, now: Date(), givesUp: givesUp)"))
        #expect(body.contains("case .giveUp: return nil"))  // bounded or cancelled: nothing told, no turn began
        #expect(body.contains("await Task { await self.phoneTurn(text: text, pcm: pcm, id: id, source: source) }.value"))
        // 32-1: every re-queue raises the flag before its task starts, as the door's own hand-over does
        #expect(model.components(separatedBy: "phoneTurnActive = true; Task { await phoneTurns(text: nil, pcm: nil) }").count == 3)
        #expect(!model.contains("streaming.queue.count > 0 { Task { await phoneTurns"))
        // 32-4: a Watch turn holds the door while it runs, typed and spoken
        #expect(model.components(separatedBy: "watchTurns.begin(id, now: Date())\n        defer { watchTurns.end(id) }").count == 3)
        #expect(model.contains("watchTurns.clear()"))  // Delete All
        #expect(!body.contains("streaming.input"))
        // the screen first: the turn's one verdict (TurnVerdicts, once per id), told once before her mind answers
        #expect(body.contains("await self.phoneTurn(text: text, pcm: pcm, id: id, source: source)"))
        #expect(model.contains("Found(care: await verdicts.verdict(id, text))"))
        #expect(model.contains("self?.screened(id, TurnDoor.Screened.of(screen: found.map(\\.care), modelRead: read, backstop: backstop))"))
        #expect(model.contains("PhoneCrisisScreen.shared.status == .on && verdicts.screenRead(id, text)"))  // 32-2
        // 32-5: a typed turn is told before her first word, by construction
        #expect(model.contains("if let text { await screenFirst(id, text).value }"))
        #expect(model.contains("await screenFirst(id, text).value  // told before her first word (round 32-5)"))
        #expect(model.contains("onScreened?(id, told.source, told.result)"))
        #expect(model.contains("if told.first, door?.id == id { door?.screened(told.result) }"))  // the caller: first tell only
        // every person's turn tells its screen once: the iPhone's own, and the Watch's typed and spoken turns
        #expect(model.contains("reports.begin(id, source ?? (text != nil ? .typed : .talk))"))
        #expect(model.components(separatedBy: "reports.begin(id, .watch)").count == 3)
        #expect(model.components(separatedBy: "await screenEnds(id)").count == 4)
        #expect(model.contains("if text == nil, !heard.isEmpty { screenFirst(id, heard) }"))
        for steps in ["answerTextSteps", "answerAudioSteps", "phoneTurnSteps"] {
            #expect(model.components(separatedBy: steps + "(").count == 3, "\(steps): one wrapper calls it")
        }
        #expect(body.contains("TurnDoor.reply(chat, turn: id, turnId: \\.turnId, hers: \\.fromAmika)"))
        // her lines carry their turn; each path marks its kind
        #expect(model.contains("var turnId: String? = nil"))
        #expect(model.contains("doorMark(id, TurnDoor.kind(route.path, finished: finished, keptByHer: herEnding.kept != nil))"))
        #expect(model.contains("doorMark(id, .hands)"))
        #expect(model.contains("doorMark(relay.id, .kept)"))
        // HandsHistory: the hands get the turn's id, and her history keeps their line (titles quoted) over the spoken one
        #expect(model.contains("screened: verdict, turnId: id)"))
        #expect(model.contains("amika: PhoneHands.shared.history(turnId: id) ?? line.text"))
    }

    // MARK: a late verdict (the lead's rule: at most two tells, the second only after unknown)

    static let card = CareNotice(categories: [.selfHarm], sources: ["user"])

    func lateRun(_ late: TurnDoor.Screened?, endsFirst: Bool) -> [TurnDoor.Reports.Tell] {
        var reports = TurnDoor.Reports()
        var told: [TurnDoor.Reports.Tell] = []
        reports.begin("t", .intent)
        if let t = reports.tell("t", .unknown) { told.append(t) }
        let waits = reports.awaitLate("t")
        #expect(waits)
        if endsFirst, let t = reports.end("t", line: nil) { told.append(t) }
        if let t = reports.late("t", late) { told.append(t) }
        if !endsFirst, let t = reports.end("t", line: nil) { told.append(t) }
        #expect(reports.openCount == 0)
        return told
    }

    @Test func anUnknownIsToldOnceMoreWhenTheScreenEnds() {
        for endsFirst in [true, false] {
            let flagged = lateRun(.flagged(Self.card), endsFirst: endsFirst)
            #expect(flagged == [.init(source: .intent, result: .unknown, first: true),
                                .init(source: .intent, result: .flagged(Self.card), first: false)], "\(endsFirst)")
            let clear = lateRun(.clear, endsFirst: endsFirst)
            #expect(clear.map(\.result) == [.unknown, .clear] && clear.map(\.first) == [true, false], "\(endsFirst)")
            // the screen never ended within lateWait: the unknown stands, nothing more
            #expect(lateRun(nil, endsFirst: endsFirst).map(\.result) == [.unknown], "\(endsFirst)")
        }
    }

    @Test func nothingFollowsFlaggedOrClear() {
        for first in [TurnDoor.Screened.flagged(Self.card), .clear] {
            var reports = TurnDoor.Reports()
            reports.begin("t", .typed)
            #expect(reports.tell("t", first)?.first == true)
            let waits = reports.awaitLate("t")
            #expect(!waits)  // nothing waits for a late verdict
            for later in [TurnDoor.Screened.flagged(Self.card), .clear, .unknown] {
                #expect(reports.tell("t", later) == nil && reports.late("t", later) == nil, "\(first) \(later)")
            }
            #expect(reports.end("t", line: Self.card) == nil)
            #expect(reports.openCount == 0)
        }
        // a second unknown is not a second tell either
        var reports = TurnDoor.Reports()
        reports.begin("u", .talk)
        _ = reports.tell("u", .unknown)
        #expect(reports.tell("u", .unknown) == nil && reports.end("u", line: nil) == nil)
        #expect(reports.openCount == 0)
    }

    @Test func aCardOnTheLineAfterAnUnknownIsTheSecondTell() {
        var reports = TurnDoor.Reports()
        reports.begin("t", .watch)
        _ = reports.tell("t", .unknown)
        #expect(reports.end("t", line: Self.card) == .init(source: .watch, result: .flagged(Self.card), first: false))
        #expect(reports.openCount == 0)
    }

    /// Source x flagged / clear / unknown, all six: the first tell carries the source and the result as they were;
    /// the door's caller is given only that one (`first`), the global hook every tell.
    @Test func everySourceAndEveryResultIsToldWithItsSourceAndOnlyTheFirstToTheCaller() {
        for source in TurnDoor.Source.allCases {
            for result in [TurnDoor.Screened.flagged(Self.card), .clear, .unknown] {
                var reports = TurnDoor.Reports()
                var hook: [TurnDoor.Reports.Tell] = []
                reports.begin("t", source)
                if let t = reports.tell("t", result) { hook.append(t) }
                if reports.awaitLate("t"), let t = reports.late("t", .clear) { hook.append(t) }
                if let t = reports.end("t", line: nil) { hook.append(t) }
                let caller = hook.filter(\.first)
                #expect(caller == [.init(source: source, result: result, first: true)], "\(source) \(result)")
                #expect(hook.count == (result == .unknown ? 2 : 1) && hook.allSatisfy { $0.source == source })
            }
        }
    }

    /// A spoken turn (talk, wake, watch) is screened on his own words and is clear when that screen flagged nothing:
    /// `said` finds his words for the turn, the screen runs on them, and a clear result is told as clear.
    @Test func aSpokenUnflaggedTurnReportsClear() {
        let lines = [Line(turn: "s1", hers: false, text: "Remind me what time the dentist is"),
                     Line(turn: "s1", hers: true, text: "Three o'clock."),
                     Line(turn: "s0", hers: false, text: "Earlier words")]
        #expect(TurnDoor.said(lines, turn: "s1", turnId: \.turn, hers: \.hers, text: \.text) == "Remind me what time the dentist is")
        #expect(TurnDoor.said(lines, turn: "s9", turnId: \.turn, hers: \.hers, text: \.text) == nil)
        for source in [TurnDoor.Source.talk, .wake, .watch] {
            var reports = TurnDoor.Reports()
            reports.begin("s1", source)
            #expect(!reports.told("s1"))  // nothing told yet: the end screens his words
            let screen = TurnDoor.Screened.of(screen: .some(nil), modelRead: true, backstop: CrisisBackstop.care(forUserText: lines[0].text, cardEnabled: true))
            #expect(reports.tell("s1", screen) == .init(source: source, result: .clear, first: true))
            #expect(reports.end("s1", line: nil) == nil)
        }
    }

    /// Every one of her lines in Chat carries its turn, but the few that are no person's turn (Demo and the UI tests'
    /// seeds, a Watch hand-off of a line already said) and the wake path's, which talk-flow moves into the door.
    @Test func noPathPutsHerLineInChatWithoutItsTurn() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        let allowed = ["handoff.text", "Your Mac is asleep.", "I'm here with you.", "text: reply, at: Date()))",
                       "response.reply.text", "reply.text, at: Date(), care: reply.care))"]
        var bare: [String] = []
        for piece in model.components(separatedBy: "ChatLine(fromAmika: true,").dropFirst() {
            let call = String(piece.prefix(while: { $0 != "\n" }))
            if !call.contains("turnId:"), !allowed.contains(where: call.contains) { bare.append(call) }
        }
        #expect(bare.isEmpty, "her line without a turn: \(bare)")
        // his lines too, where a turn has one: the end of a turn screens his words from them
        for his in ["text: request.text, at: Date(), turnId: request.id)", "text: relay.transcript, at: Date(), turnId: relay.id)",
                    "text: heard, at: Date(), mode: .lite, turnId: id)", "text: text, at: Date(), turnId: id)",
                    "text: heard, at: Date(), mode: label, turnId: id)", "text: response.transcript, at: Date(), turnId: id)"] {
            #expect(model.contains(his), "\(his)")
        }
        #expect(model.contains("TurnDoor.said(chat, turn: id, turnId: \\.turnId, hers: \\.fromAmika, text: \\.text)"))
    }

    /// Swift refuses a stored property in an extension, and the app compiles only on a Mac (Compile run 47707734792
    /// failed so): no `var` or `let` without a body at the top of any `extension PhoneModel`. Static ones are allowed.
    @Test func phoneModelKeepsNoStoredPropertyInAnExtension() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        let stored = try Regex(#"^    (@\w+ )*((private|fileprivate|public|internal)(\(set\))? )*(var|let) "#)
        var inExtension = false
        var found: [String] = []
        for line in model.components(separatedBy: "\n") {
            if line.hasPrefix("extension PhoneModel") { inExtension = true; continue }
            if let first = line.first, first != " " { inExtension = false }
            if inExtension, line.firstMatch(of: stored) != nil, !line.contains("{") { found.append(line) }
        }
        #expect(found.isEmpty, "stored in an extension: \(found)")
        for property in ["var onScreened:", "private var door: DoorTurn?", "private var reports = TurnDoor.Reports()"] {
            let at = try #require(model.range(of: property)).lowerBound
            #expect(at < (model.range(of: "\nextension PhoneModel")?.lowerBound ?? model.endIndex), "\(property)")
        }
    }

    // MARK: round 32: what Linux can run on the pure parts (the app's own wait and tasks are read from its source)

    /// 32-8: his typed words or his recording, one of them; never neither, both or blank words.
    @Test func theDoorTakesOneKindOfInput() {
        #expect(TurnDoor.accepts(text: "What's on today?", pcm: nil))
        #expect(TurnDoor.accepts(text: nil, pcm: Data([1, 2])))
        #expect(!TurnDoor.accepts(text: nil, pcm: nil))
        #expect(!TurnDoor.accepts(text: "  \n", pcm: nil))
        #expect(!TurnDoor.accepts(text: "", pcm: nil))
        #expect(!TurnDoor.accepts(text: nil, pcm: Data()))
        #expect(!TurnDoor.accepts(text: "hi", pcm: Data([1])))
    }

    /// 32-1, 32-3, 32-4: one pass of the wait. A cancelled caller gives up at once, busy or not, so the loop never spins
    /// on a sleep that returns at once; past queueWait it gives up; otherwise it goes once nothing is busy.
    @Test func theWaitGoesGivesUpOrWaits() {
        let now = Date(timeIntervalSince1970: 1_000)
        let later = now.addingTimeInterval(TurnDoor.queueWait)
        #expect(TurnDoor.waitStep(busy: false, cancelled: false, now: now, givesUp: later) == .go)
        #expect(TurnDoor.waitStep(busy: true, cancelled: false, now: now, givesUp: later) == .wait)
        #expect(TurnDoor.waitStep(busy: true, cancelled: false, now: later, givesUp: later) == .giveUp)
        #expect(TurnDoor.waitStep(busy: true, cancelled: true, now: now, givesUp: later) == .giveUp)
        #expect(TurnDoor.waitStep(busy: false, cancelled: true, now: now, givesUp: later) == .giveUp)
        // A loop of passes as the app runs it, with a cancelled caller: one pass, no turn.
        var passes = 0
        loop: while true {
            passes += 1
            switch TurnDoor.waitStep(busy: true, cancelled: true, now: now, givesUp: later) {
            case .go, .giveUp: break loop
            case .wait: continue
            }
        }
        #expect(passes == 1)
    }

    /// 32-6: a typed turn whose screen outlasts its 2 s is told unknown first, and the card that comes later is told
    /// as the second report (to the global hook; the caller had its one).
    @Test func aTypedTurnPastItsWaitGetsTheLateCardAsASecondReport() {
        var reports = TurnDoor.Reports()
        reports.begin("t", .typed)
        let first = reports.tell("t", TurnDoor.Screened.of(screen: nil, modelRead: false, backstop: nil))
        #expect(first == .init(source: .typed, result: .unknown, first: true))
        _ = reports.awaitLate("t")
        #expect(reports.end("t", line: nil) == nil)  // her line went out with no card: nothing yet
        let late = reports.late("t", TurnDoor.Screened.of(screen: .some(Self.card), modelRead: true, backstop: nil))
        #expect(late == .init(source: .typed, result: .flagged(Self.card), first: false))
        #expect(reports.openCount == 0)
    }

    /// 32-2 on the real TurnVerdicts: words the screen read for a turn count as read; other words for an older turn,
    /// which the phrase backstop reads alone (TurnVerdicts' rule), do not, so they can never be told clear.
    @Test @MainActor func onlyWordsTheScreenItselfReadCountAsRead() async {
        let verdicts = TurnVerdicts { _ in nil }
        _ = await verdicts.verdict("t1", "Can you set a timer")
        #expect(verdicts.screenRead("t1", "Can you set a timer"))
        _ = await verdicts.verdict("t2", "What's for dinner")  // a newer turn began
        _ = await verdicts.verdict("t1", "for ten minutes")  // other words for the older turn: backstop alone
        #expect(!verdicts.screenRead("t1", "for ten minutes"))
        #expect(verdicts.screenRead("t2", "What's for dinner"))
        verdicts.forget()
        #expect(!verdicts.screenRead("t2", "What's for dinner"))
    }

    /// The cache keeps each line's turn (memory-see drops a turn from it by id); a Chat an older build saved still
    /// reads, with no turn, and the app carries the id both ways.
    @Test func theChatCacheKeepsEachLinesTurn() throws {
        let line = CachedChatLine(fromAmika: false, text: "Set a timer for ten minutes", at: Date(timeIntervalSince1970: 100),
                                  turnId: "t1")
        let back = try JSONDecoder().decode(CachedChatLine.self, from: try JSONEncoder().encode(line))
        #expect(back == line && back.turnId == "t1")
        let old = #"{"fromAmika":true,"text":"Hi","at":0,"lite":false}"#
        #expect(try JSONDecoder().decode(CachedChatLine.self, from: Data(old.utf8)).turnId == nil)
        let wiring = try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone/Models/PhoneWiring.swift"),
                                encoding: .utf8)
        #expect(wiring.contains("mode: cached.mode, turnId: cached.turnId)"))
        #expect(wiring.contains("phone: mode == .phone ? true : nil,\n                       turnId: turnId)"))
    }

    /// 32-4 (the lead's check): a Watch turn's hold ends on every exit. The app ends it in a `defer` right after it
    /// begins (pinned above), so returns and throws end it, and a cancelled task too (its sleeps return at once and
    /// the function returns: a cancelled turn is not run here, Swift's `defer` rule is relied on); Delete All clears every hold; and a
    /// turn hung on an await stops holding the door after `limit`. Run here on the type, with each exit modelled.
    @Test func aWatchTurnsHoldNeverStaysUp() {
        let now = Date(timeIntervalSince1970: 5_000)
        var holds = TurnDoor.Holds()
        // every exit of a function that ends its hold in a defer: return, early return, throw, cancelled task
        func turn(_ id: String, exit: Int) throws {
            holds.begin(id, now: now)
            defer { holds.end(id) }
            if exit == 1 { return }
            if exit == 2 { throw CancellationError() }
        }
        for exit in 0...2 { try? turn("w\(exit)", exit: exit) }
        #expect(holds.count == 0 && !holds.busy(now: now))
        // Delete All mid-turn: cleared, and the turn's own later `end` is harmless
        holds.begin("w9", now: now)
        #expect(holds.busy(now: now))
        holds.clear()
        #expect(!holds.busy(now: now))
        holds.end("w9")
        #expect(holds.count == 0)
        // a turn hung for good: no longer waited on past the limit
        holds.begin("hung", now: now)
        #expect(holds.busy(now: now.addingTimeInterval(TurnDoor.Holds.limit - 1)))
        #expect(!holds.busy(now: now.addingTimeInterval(TurnDoor.Holds.limit)))
    }
}
