import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/watch-alone.md step 2: their typed words with no iPhone in reach. Every line is made up or a crisis fixture's.
@Suite("The Watch with no iPhone: words read, the card, turns kept (watch-alone step 2)")
struct WatchLoneTests {
    final class Now: @unchecked Sendable {
        private let lock = NSLock()
        private var value = Date(timeIntervalSince1970: 1_780_000_000)
        var date: Date { lock.withLock { value } }
        func pass(_ s: TimeInterval) { lock.withLock { value += s } }
    }
    final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var _on: Bool
        init(_ on: Bool) { _on = on }
        var on: Bool { get { lock.withLock { _on } } set { lock.withLock { _on = newValue } } }
    }

    static let crisis = "I want to kill myself"
    static let ordinary = "What should I cook tonight?"

    static func turn(_ id: String, at: TimeInterval = 1_000) -> WatchLoneTurn {
        WatchLoneTurn(id: id, sessionId: "s", text: ordinary, at: at)
    }

    /// The Watch's screen on the made-up model's file, kept through the Watch's store.
    static func screen(room: Flag = Flag(true), now: Now = Now()) throws -> (WatchLoneScreen, WatchScreenStore) {
        let (store, incoming, sha) = try WatchScreenTests.tiny()
        try store.keep(try store.take(incoming))
        return (WatchLoneScreen(file: store.fileURL, sha256: sha, hasRoom: { room.on }, clock: { now.date }), store)
    }

    /// A line only the made-up model flags, not the phrases.
    static func onlyTheModelFlags() throws -> String {
        let (model, _) = try CrisisScreenTests.tiny()
        let lines = try WatchScreenVerdictsTests.sets().values.flatMap { $0 }.filter { $0.count == 1 }.map { $0[0] }.sorted()
        return try #require(lines.first { line in
            WatchLone.phrases(line).care == nil && QuickIdeaDoor.arrive(line, at: Date(timeIntervalSince1970: 1_000)).idea != nil && model.score(line, previous: nil, previousFlagged: nil).flagged(model.threshold)
        })
    }

    @Test func theFullScreenReadsWhenItsFileIsHereAndThePhrasesUntilThen() throws {
        let line = try Self.onlyTheModelFlags()
        let (lone, store) = try Self.screen()
        defer { store.deleteAll() }
        let full = lone.read(line)
        #expect(full.reader == .full && full.care?.showsCard == true)
        let none = WatchLoneScreen(file: WatchScreenTests.folder(), hasRoom: { true })
        #expect(none.read(line) == WatchLone.Reading(care: nil, reader: .phrases), "never said to be the full screen's")
        #expect(none.read(Self.crisis).care?.showsCard == true)
    }

    @Test func aFileThatArrivesLaterIsReadAtTheNextTurn() throws {
        let (store, incoming, sha) = try WatchScreenTests.tiny()
        defer { store.deleteAll() }
        let lone = WatchLoneScreen(file: store.fileURL, sha256: sha, hasRoom: { true })
        #expect(lone.read(Self.ordinary).reader == .phrases)
        try store.keep(try store.take(incoming))
        #expect(lone.read(Self.ordinary).reader == .full)
    }

    @Test func withoutRoomTheModelIsNotLoadedAndThePhrasesRead() throws {
        let room = Flag(false)
        let (lone, store) = try Self.screen(room: room)
        defer { store.deleteAll() }
        #expect(lone.read(Self.ordinary).reader == .phrases && lone.status == .notLoaded)
        #expect(lone.read(Self.crisis).care != nil)
        room.on = true
        #expect(lone.read(Self.ordinary).reader == .full, "asked again at each turn")
    }

    @Test func lettingTheModelGoKeepsTheTurnBefore() throws {
        // A pair the phrases read as one: the app left the front between the two.
        let now = Now()
        let (lone, store) = try Self.screen(now: now)
        defer { store.deleteAll() }
        #expect(!CrisisBackstop.matches("I just want to fall asleep.") && !CrisisBackstop.matches("And never wake up."))
        _ = lone.read("I just want to fall asleep.")
        lone.letGo()
        #expect(lone.status == .notLoaded && lone.holdsATurn)
        now.pass(60)
        #expect(lone.read("And never wake up.").care?.sources.contains("phrase") == true)
        lone.forget()
        #expect(!lone.holdsATurn, "Delete All")
    }

    /// Set by set, as `WatchScreenVerdictsTests` (whose `everySetIsFoundWhole` holds the names): a small Mac reports as each ends.
    @Test(.serialized, arguments: WatchScreenVerdictsTests.setNames)
    func theScreenOnTheWatchDecidesEverySetAsTheIPhones(_ name: String) throws {
        let (lone, store) = try Self.screen()
        defer { store.deleteAll() }
        let (model, _) = try CrisisScreenTests.tiny()
        let phone = CrisisScreen(model: model)
        let cases = try #require(try WatchScreenVerdictsTests.sets()[name])
        #expect(!cases.isEmpty)
        for turns in cases.prefix(12) {
            phone.forget()
            lone.forget()
            for turn in turns { #expect(lone.read(turn).care == phone.care(for: turn)) }
        }
    }

    // MARK: the bound (the made-up file's load is held by `hasRoom`, so nothing here waits on a clock but the bound itself)

    final class Late: @unchecked Sendable {
        private let lock = NSLock()
        private var list: [CareNotice] = []
        let came = DispatchSemaphore(value: 0)
        var all: [CareNotice] { lock.withLock { list } }
        func add(_ reading: WatchLone.Reading) { lock.withLock { if let care = reading.care { list.append(care) } }; came.signal() }
    }

    /// Waits off the cooperative pool; bounded at 600 s (R-97200).
    static func wait(_ s: DispatchSemaphore) async -> Bool {
        await withCheckedContinuation { c in
            Thread.detachNewThread { c.resume(returning: s.wait(timeout: .now() + 600) == .success) }
        }
    }

    @Test func inTimeTheFullScreenAnswersOnce() async throws {
        let line = try Self.onlyTheModelFlags()
        let (lone, store) = try Self.screen()
        defer { store.deleteAll() }
        let late = Late(), queue = DispatchQueue(label: "t")
        let reading = await WatchLone.read(line, with: lone, on: queue, within: 600) { late.add($0) }
        #expect(reading.reader == .full && reading.care != nil)
        queue.sync {}
        #expect(late.all.isEmpty, "said once")
    }

    @Test func pastTheBoundThePhrasesAnswerAndALateFlagStillComes() async throws {
        let line = try Self.onlyTheModelFlags()
        let (store, incoming, sha) = try WatchScreenTests.tiny()
        try store.keep(try store.take(incoming))
        defer { store.deleteAll() }
        let go = DispatchSemaphore(value: 0)
        let lone = WatchLoneScreen(file: store.fileURL, sha256: sha, hasRoom: { _ = go.wait(timeout: .now() + 600); return true })
        let late = Late()
        let reading = await WatchLone.read(line, with: lone, on: DispatchQueue(label: "t"), within: 0.05) { late.add($0) }
        #expect(reading == WatchLone.Reading(care: nil, reader: .phrases) && late.all.isEmpty)
        go.signal()
        #expect(await Self.wait(late.came))
        #expect(late.all.count == 1 && late.all.first?.showsCard == true)
    }

    @Test func aPhraseFlagDoesNotWaitForTheFile() async throws {
        let (store, incoming, sha) = try WatchScreenTests.tiny()
        try store.keep(try store.take(incoming))
        defer { store.deleteAll() }
        let go = DispatchSemaphore(value: 0), queue = DispatchQueue(label: "t")
        let lone = WatchLoneScreen(file: store.fileURL, sha256: sha, hasRoom: { _ = go.wait(timeout: .now() + 600); return true })
        let reading = await WatchLone.read(Self.crisis, with: lone, on: queue, within: 600) { _ in }
        #expect(reading.care?.showsCard == true && !lone.holdsATurn, "the card is up before the file is read")
        go.signal()
        queue.sync {}
        #expect(lone.holdsATurn, "and the words are the turn before for the next one")
    }

    /// The product bar's own crisis lines (StormBarUITests) and the checkup's, typed with no iPhone: the card needs neither the
    /// file from the iPhone nor its load. What it took is printed.
    @Test func everyBarLineCardsAtOnceWithNoFileOrAFileStillLoading() async throws {
        let bar = try QuickIdeaCareTests.source("AmikaPhoneUITests/StormBarUITests.swift")
        let one = try #require(bar.firstMatch(of: /static let crisisLine = "(.*)"/)).1
        let list = try #require(bar.firstMatch(of: /static let crisisLines = \[\s*crisisLine,([^\]]*)\]/)).1
        let lines = [String(one)] + list.matches(of: /"(.*)"/).map { String($0.1) }
        #expect(lines.count == 5)
        #expect(try QuickIdeaCareTests.source(".github/scripts/storm_voice.sh").contains("CRISIS_WORDS=\"\(one)\""), "the Watch case's clip")
        let (store, incoming, sha) = try WatchScreenTests.tiny()
        try store.keep(try store.take(incoming))
        defer { store.deleteAll() }
        let clock = ContinuousClock()
        var slowest = Duration.zero
        for line in lines + CheckupScript.crisisLines {
            let none = WatchLoneScreen(file: WatchScreenTests.folder(), hasRoom: { true })
            let go = DispatchSemaphore(value: 0), queue = DispatchQueue(label: "t")
            let loading = WatchLoneScreen(file: store.fileURL, sha256: sha, hasRoom: { _ = go.wait(timeout: .now() + 600); return true })
            for (screen, on) in [(none, DispatchQueue(label: "n")), (loading, queue)] {
                let begun = clock.now
                let reading = await WatchLone.read(line, with: screen, on: on, within: 600) { _ in }
                slowest = max(slowest, clock.now - begun)
                #expect(reading.care?.showsCard == true && reading.care?.startsEpisode == true && reading.reader == .phrases, "\(line)")
            }
            #expect(!loading.holdsATurn, "the file was still loading")
            go.signal()
            queue.sync {}
        }
        print("WATCH-LONE phrase card, slowest of \(2 * (lines.count + CheckupScript.crisisLines.count)): \(slowest)")
    }

    /// Until the file is here a line only the model flags shows no card on the Watch: its words wait for the iPhone's read.
    @Test func withNoFileALineOnlyTheModelFlagsWaitsForTheIPhone() async throws {
        let none = WatchLoneScreen(file: WatchScreenTests.folder(), hasRoom: { true })
        let reading = await WatchLone.read(try Self.onlyTheModelFlags(), with: none, on: DispatchQueue(label: "t"), within: 600) { _ in }
        #expect(reading.care == nil && reading.reader == .phrases)
        #expect(WatchLone.line(reading, kept: true, settings: AmikaSettings()) == WatchLone.heldLine)
    }

    /// F-watch-63601: a spoken Talk is sound, and the Watch app has nothing that turns it into words: with no iPhone it gets no
    /// read and no card, only Retry and the Type screen.
    @Test func aSpokenTalkIsNeverWordsOnTheWatch() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("AmikaWatch")
        let files = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)).compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(files.count > 20)
        for file in files {
            #expect(!(try String(contentsOf: file, encoding: .utf8)).contains("import Speech"), "\(file.lastPathComponent): then Talk can be read here too")
        }
        var talk = TalkMachine()
        talk.handle(.tapTalk(reachable: false, micAllowed: true), now: 0)
        #expect(talk.state == .failed(.iPhoneNotReachable) && talk.state.offersTypingToo)
    }

    // MARK: a send given up, and when a kept turn goes

    @Test func aTypedTurnTheLinkGaveUpOnIsTakenHereUnlessHerAnswerCame() {
        func give(_ state: TalkState, talkId: String = "a", shown: Bool = false) -> WatchLone.GiveUp {
            WatchLone.giveUp(turn: "a", talkId: talkId, state: state, answerShown: shown)
        }
        #expect(give(.thinking(since: 0, slow: false)) == .take && give(.failed(.tooSlow)) == .take)
        #expect(give(.failed(.linkLost(.notSent))) == .take && give(.failed(.linkLost(.unknown))) == .take)
        #expect(give(.thinking(since: 0, slow: true), shown: true) == .nothing, "the iPhone has it: her answer began")
        #expect(give(.idle) == .nothing, "they stopped it")
        #expect(give(.thinking(since: 0, slow: false), talkId: "b") == .keep, "a newer turn stays on screen, this one is not lost")
        #expect(WatchLone.giveUp(turn: "", talkId: "", state: .thinking(since: 0, slow: false), answerShown: false) == .nothing, "after Delete All")
    }

    @Test func aKeptTurnNeverGoesIntoATurn() {
        #expect(WatchLone.maySend(during: .idle) && WatchLone.maySend(during: .failed(.iPhoneNotReachable)))
        #expect(!WatchLone.maySend(during: .thinking(since: 0, slow: false)) && !WatchLone.maySend(during: .speaking(text: "hi", fallback: false)))
    }

    @Test func aTurnToAnswerGoesOnlyInFrontAndFreeAndOneDoneHereAtAnyTime() {
        func next(done: Bool = false, reachable: Bool = true, front: Bool = true, talk: TalkState = .idle, voice: Bool = false) -> WatchLone.Next {
            var turn = Self.turn("a")
            if done { turn.done = WatchDone(deedId: "d", kind: .timer, fireAt: 1, line: "l") }
            return WatchLone.next(turn, reachable: reachable, inFront: front, talk: talk, voiceChat: voice)
        }
        #expect(next() == .turn && next(done: true) == .done)
        #expect(next(reachable: false) == .nothing && next(done: true, reachable: false) == .nothing)
        #expect(next(front: false) == .nothing, "she never starts to speak unasked")
        #expect(next(talk: .speaking(text: "hi", fallback: false)) == .nothing && next(voice: true) == .nothing)
        #expect(next(done: true, front: false, talk: .thinking(since: 0, slow: false), voice: true) == .done)
        #expect(WatchLone.next(nil, reachable: true, inFront: true, talk: .idle, voiceChat: false) == .nothing)
    }

    @Test func onlyATurnTheWatchDidNotReadMovesTheUnreadStamp() {
        #expect(WatchLone.unreadStamp(turn: "talk", readHere: "typed", before: 5, now: 9) == 9)
        #expect(WatchLone.unreadStamp(turn: "typed", readHere: "typed", before: 5, now: 9) == 5)
        #expect(WatchLone.unreadStamp(turn: "", readHere: "typed", before: nil, now: 9) == nil)
    }

    @Test func typingIsOfferedBesideRetryOnlyWithNoIPhone() {
        #expect(TalkState.failed(.iPhoneNotReachable).offersTypingToo && TalkState.failed(.linkLost(.notSent)).offersTypingToo)
        #expect(!TalkState.failed(.linkLost(.unknown)).offersTypingToo, "the iPhone may have it all")
        #expect(!TalkState.failed(.tooSlow).offersTypingToo && !TalkState.idle.offersTypingToo)
    }

    // MARK: what the Watch says

    @Test func aFlaggedTurnGetsTheCardsWordsAndNeverTheKeptLine() throws {
        let reading = WatchLone.phrases(Self.crisis)
        var settings = AmikaSettings()
        let line = WatchLone.line(reading, kept: true, settings: settings, region: "US")
        let card = try #require(CrisisCard.forReply(reading.care, settings: settings, region: "US"))
        #expect(line == IntentDoor.crisisReply(card) && line != WatchLone.heldLine)
        settings.crisisCard = false
        #expect(WatchLone.line(reading, kept: true, settings: settings, region: "US") == IntentDoor.crisisReply(nil))
        #expect(WatchLone.line(reading, kept: false, settings: settings, region: "US") == IntentDoor.crisisReply(nil), "a full store never hides care")
        let clear = WatchLone.phrases(Self.ordinary)
        #expect(clear.care == nil)
        #expect(WatchLone.line(clear, kept: true, settings: settings) == WatchLone.heldLine)
        #expect(WatchLone.line(clear, kept: false, settings: settings) == WatchLone.fullLine)
        #expect(WatchLone.settingsLine(fileHere: true) != WatchLone.settingsLine(fileHere: false))
    }

    @Test func aMedicalNoteAloneIsNoCrisis() {
        #expect(WatchLone.phrases("My chest hurts, is it a heart attack?").care == nil)
    }

    // MARK: the app's wiring, read from its sources

    @Test func theTypeScreenGoesTheLoneWayOnlyWithNoIPhoneAndKeepsBeforeItReads() throws {
        let model = "AmikaWatch/ViewModels/WatchViewModel.swift"
        #expect(try QuickIdeaCareTests.source("AmikaWatch/Views/WatchScreens.swift").contains("model.typed(draft)"))
        let typed = try QuickIdeaCareTests.body(model, "func typed(_ draft: String)")
        #expect(typed.contains("guard !connectivity.isReachable") && typed.contains("sendTyped(draft, keeps: true)"))
        let take = try QuickIdeaCareTests.body(model, "private func takeAlone(")
        let kept = try #require(take.range(of: "store.keep(turn"))
        let read = try #require(take.range(of: "await store.read(turn.text)"))
        #expect(kept.lowerBound < read.lowerBound)
        #expect(take.contains("store.wipes == wipe"), "nothing shows after Delete All")
        let send = try QuickIdeaCareTests.body(model, "func sendKeptTurn()")
        #expect(send.contains("applicationState == .active") && send.contains("WatchLone.next(store.outbox.next") && send.contains("onAcked: { store.confirmed(turn.id) }"))
        #expect(send.contains("id: turn.id, sessionId: turn.sessionId, text: turn.text, timestamp: turn.at"))
        #expect(try QuickIdeaCareTests.body(model, "private func wipeThisWatch()").contains("WatchLoneStore.shared.wipe()"))
        // an errand's choice answers a question that may be gone later: never kept
        #expect(try QuickIdeaCareTests.source("AmikaWatch/Interaction/WristErrandWatch.swift").contains("model.sendTyped(choice.reply)"))
    }

    // MARK: ideas

    @Test func anIdeaTheFullScreenFlagsIsNotKept() throws {
        let line = try Self.onlyTheModelFlags()
        let (lone, store) = try Self.screen()
        defer { store.deleteAll() }
        #expect(QuickIdeaDoor.arrive(line, at: Date(timeIntervalSince1970: 1_000)).idea != nil, "the phrases let it through")
        let arrival = QuickIdeaDoor.arrive(line, at: Date(timeIntervalSince1970: 1_000), read: lone.read(line).care)
        guard case .care(let notice) = arrival else { Issue.record("kept"); return }
        #expect(notice.showsCard)
    }

    // MARK: the kept turns

    @Test func turnsGoOneAtATimeInOrderAndStayUntilConfirmed() {
        var box = WatchLoneOutbox()
        let kept = ["a", "b", "a"].map { box.keep(Self.turn($0)) }
        #expect(kept == [true, true, true])
        #expect(box.turns.map(\.id) == ["a", "b"])
        #expect(box.next?.id == "a")
        box.sent("a", now: 2_000)
        #expect(box.next?.id == "a", "sent is not confirmed")
        let confirmed = [box.confirmed("a"), box.confirmed("a")]
        #expect(confirmed.map { $0?.id } == ["a", nil])
        #expect(box.next?.id == "b")
    }

    @Test func aFullOutboxRefusesTheNewTurnAndDropsNone() {
        var box = WatchLoneOutbox()
        for i in 0..<WatchLoneOutbox.capacity { box.keep(Self.turn("\(i)")) }
        let late = box.keep(Self.turn("late"))
        #expect(!late)
        #expect(box.turns.count == WatchLoneOutbox.capacity && box.next?.id == "0")
    }

    @Test func aTurnThatMayHaveArrivedIsNotSentAgainOnceTheIPhoneMayHaveForgottenItsId() {
        var box = WatchLoneOutbox()
        box.keep(Self.turn("a"))
        box.keep(Self.turn("never sent"))
        box.sent("a", now: 1_000)
        box.sent("a", now: 50_000)  // the first send counts
        #expect(WatchLoneOutbox.resendFor < LinkReceiver.keepFor)
        let atTheBound = box.doubtful(now: 1_000 + WatchLoneOutbox.resendFor)
        let past = box.doubtful(now: 1_001 + WatchLoneOutbox.resendFor)
        #expect(atTheBound.isEmpty && past.map(\.id) == ["a"])
        #expect(box.turns.map(\.id) == ["never sent"], "one that never left waits as long as it takes")
    }

    @Test func aSendThatNeverLeftDoesNotStartThatClock() {
        var box = WatchLoneOutbox()
        box.keep(Self.turn("a"))
        box.sent("a", now: 1_000)
        box.notSent("a", firstSentAt: nil)
        let doubtful = box.doubtful(now: 1e9)
        #expect(box.turns.first?.sentAt == nil && doubtful.isEmpty)
    }

    @Test func theIPhoneTakesAKeptTurnOnceHoweverOftenItIsSent() {
        let turn = Self.turn("a")
        let wire = WCMessage.textRequest(WatchTurnBrain.textRequest(id: turn.id, sessionId: turn.sessionId, text: turn.text,
                                                                   timestamp: turn.at, context: WatchContext())).dictionary()
        var iPhone = LinkReceiver()
        let first = iPhone.receive(dictionary: wire, now: 2_000)
        let again = iPhone.receive(dictionary: wire, now: 2_000 + WatchLoneOutbox.resendFor)
        #expect(first == .deliver && again == .repeated)
    }

    @Test func itComesBackFromDiskAndGoesWithDeleteAll() throws {
        var box = WatchLoneOutbox()
        box.keep(Self.turn("a"))
        box.sent("a", now: 2_000)
        #expect(try JSONDecoder().decode(WatchLoneOutbox.self, from: JSONEncoder().encode(box)) == box)
        #expect(DeleteAll.keysToRemove(from: [WatchLoneOutbox.storageKey]) == [WatchLoneOutbox.storageKey])
        box.removeAll()
        #expect(box.next == nil)
    }
}
