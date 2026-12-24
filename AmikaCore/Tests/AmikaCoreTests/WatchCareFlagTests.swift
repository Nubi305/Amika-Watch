import Foundation
import Testing
@testable import AmikaCore

/// watch-alone, review-69: a crisis flag the Watch raised by itself reaches the iPhone without the words, and starts the
/// care episode from when they said it (R-27805). Every line is made up or a crisis fixture's.
@Suite("A crisis flag the Watch raised by itself, told to the iPhone (watch-alone, review-69)")
struct WatchCareFlagTests {
    let cal = newYork()
    /// Only the model's, and the phrases'.
    static let card = CareNotice(categories: [.selfHarm], sources: ["user"])
    static let phraseCard = CareNotice(categories: [.selfHarm], sources: ["phrase"])

    static func flag(_ id: String = "w", _ said: Date, phrase: Bool = true) -> WatchCareFlag {
        WatchCareFlag(id: id, saidAt: said.timeIntervalSince1970, phrase: phrase, alone: true)
    }

    // MARK: what goes

    @Test func itHoldsWhenAndHowItWasReadAndNoWord() throws {
        let phrase = try #require(WatchCareFlag(id: "a", saidAt: 9, reading: WatchLone.phrases(WatchLoneTests.crisis)))
        #expect(phrase == WatchCareFlag(id: "a", saidAt: 9, phrase: true, alone: true))
        let model = WatchLone.Reading(care: Self.card, reader: .full, alone: false)
        #expect(WatchCareFlag(id: "a", saidAt: 9, reading: model) == WatchCareFlag(id: "a", saidAt: 9, phrase: false, alone: false))
        #expect(WatchCareFlag(id: "a", saidAt: 9, reading: WatchLone.phrases(WatchLoneTests.ordinary)) == nil)
        #expect(WatchCareFlag(id: "a", saidAt: 9, reading: .init(care: .medicalOnly, reader: .full)) == nil, "no card, no flag")
        #expect(Set(phrase.wire().keys) == ["id", "said_at", "phrase", "alone"])
    }

    @Test func itCrossesTheLinkByItselfAndWithItsTurn() throws {
        let flag = WatchCareFlag(id: "a", saidAt: 1_780_000_000.5, phrase: false, alone: false)
        for message in [WCMessage.careFlag(flag), .careFlagAck(id: "a", timestamp: 7)] {
            // as the system's queue keeps it: a property list
            let data = try PropertyListSerialization.data(fromPropertyList: message.dictionary(), format: .binary, options: 0)
            let back = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
            #expect(WCMessage(dictionary: back) == message)
        }
        #expect(WCMessage.careFlag(flag).dictionary()["timestamp"] as? Double == flag.saidAt, "every message carries its time")
        var request = TextRequest(id: "a", sessionId: "s", text: "made up", timestamp: 5, context: WatchContext())
        #expect(WCMessage.textRequest(request).dictionary()["care_flag"] == nil)
        request.flaggedOnWatch = flag
        #expect(WCMessage(dictionary: WCMessage.textRequest(request).dictionary()) == .textRequest(request))
    }

    @Test func marksThatCannotBeReadAreTheStrongerFlag() throws {
        let flag = try #require(WatchCareFlag(wire: ["id": "a", "said_at": 5.0, "phrase": "?"]))
        #expect(flag.phrase && flag.alone)
        #expect(WatchCareFlag(wire: ["id": "", "said_at": 5.0]) == nil && WatchCareFlag(wire: ["id": "a"]) == nil)
        for said in [Double.infinity, -.infinity, .nan] { #expect(WatchCareFlag(wire: ["id": "a", "said_at": said]) == nil) }
    }

    // MARK: how it was read: alone, or beside the turn before

    @Test func aPairIsToldApartFromWordsThatAreAFlagAlone() throws {
        let (lone, store) = try WatchLoneTests.screen()
        defer { store.deleteAll() }
        _ = lone.read("I just want to fall asleep.")
        let pair = lone.read("And never wake up.")
        #expect(pair.care != nil && !pair.alone)
        lone.forget()
        _ = lone.read(WatchLoneTests.ordinary)
        let phrase = lone.read(WatchLoneTests.crisis)
        #expect(phrase.care != nil && phrase.alone, "the phrases, with a turn before")
        lone.forget()
        _ = lone.read(WatchLoneTests.ordinary)
        let model = lone.read(try WatchLoneTests.onlyTheModelFlags())
        #expect(model.care != nil && model.alone, "the model alone, with a turn before")
        lone.forget()
        #expect(lone.read(try WatchLoneTests.onlyTheModelFlags()).alone, "the first turn is beside nothing")
    }

    // MARK: waiting on the Watch

    @Test func noneIsEverDroppedForRoomOrAge() throws {
        var box = WatchLoneOutbox(), flags = WatchCareFlags()
        for i in 0...WatchLoneOutbox.capacity {
            let turn = WatchLoneTests.turn("t\(i)", at: 1)
            let kept = box.keep(turn)
            #expect(kept == (i < WatchLoneOutbox.capacity))
            flags.add(WatchCareFlag(id: turn.id, saidAt: turn.at, phrase: true, alone: true))
        }
        #expect(flags.waiting.count == WatchLoneOutbox.capacity + 1, "the 21st turn is not kept, its flag is")
        let again = flags.add(WatchCareFlag(id: "t0", saidAt: 2, phrase: true, alone: true))
        #expect(!again && flags.waiting.first?.saidAt == 1, "one flag a turn")
        // from disk, and gone only when the iPhone says so, or with Delete All
        var back = try JSONDecoder().decode(WatchCareFlags.self, from: JSONEncoder().encode(flags))
        #expect(back == flags)
        #expect(back.toSend(carried: ["t0", "t1"]).map(\.id) == flags.waiting.dropFirst(2).map(\.id))
        back.confirmed("t0")
        #expect(back.flag("t0") == nil && back.flag("t20") != nil && back.waiting.count == flags.waiting.count - 1)
        #expect(DeleteAll.keysToRemove(from: [WatchCareFlags.storageKey]) == [WatchCareFlags.storageKey])
    }

    @Test func deleteAllOnTheIPhoneDropsWhatWasSaidBeforeItAndHoldsWhatWasSaidSince() {
        let wipe = at(2026, 12, 7, 20, 0)
        #expect(Self.flag("a", at(2026, 12, 7, 19, 0)).arrival(wipeStartedAt: wipe, wiping: true) == .drop)
        #expect(Self.flag("a", at(2026, 12, 7, 19, 0)).arrival(wipeStartedAt: wipe, wiping: false) == .drop)
        #expect(Self.flag("a", at(2026, 12, 7, 20, 1)).arrival(wipeStartedAt: wipe, wiping: true) == .hold)
        #expect(Self.flag("a", at(2026, 12, 7, 20, 1)).arrival(wipeStartedAt: wipe, wiping: false) == .forward)
        #expect(Self.flag("a", at(2026, 12, 7, 19, 0)).arrival(wipeStartedAt: nil, wiping: false) == .forward)
    }

    /// The iPhone was started again between its Delete All and the flag (or the turn) said before it.
    @Test func deleteAllHoldsAcrossARestart() throws {
        let suite = "watch-care-flag-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(DeleteAll.LastStart.read(defaults) == nil)
        var door = WatchTurnDoor(marker: { false })
        door.wipeBegins(at: at(2026, 12, 7, 20, 0))
        DeleteAll.LastStart.save(door.wipeStartedAt, defaults)
        for key in DeleteAll.keysToRemove(from: [DeleteAll.LastStart.key]) { defaults.removeObject(forKey: key) }  // the wipe itself
        let next = WatchTurnDoor(marker: { false }, wipeStartedAt: DeleteAll.LastStart.read(defaults))
        #expect(!next.wiping && next.wipeStartedAt == at(2026, 12, 7, 20, 0))
        let before = at(2026, 12, 7, 19, 0), after = at(2026, 12, 7, 20, 1)
        #expect(Self.flag("a", before).arrival(wipeStartedAt: next.wipeStartedAt, wiping: next.wiping) == .drop)
        #expect(Self.flag("a", after).arrival(wipeStartedAt: next.wipeStartedAt, wiping: next.wiping) == .forward)
        #expect(next.refusesText(saidAt: before.timeIntervalSince1970) && !next.refusesText(saidAt: after.timeIntervalSince1970))
        let run = try QuickIdeaCareTests.body("AmikaPhone/Models/PhoneModel.swift", "func deleteAllMyData(")
        let begun = try #require(run.range(of: "watchDoor.wipeBegins(at: Date())"))
        let saved = try #require(run.range(of: "DeleteAll.LastStart.save(watchDoor.wipeStartedAt, .standard)"))
        let wiped = try #require(run.range(of: "await DeleteAll.run("))
        #expect(begun.lowerBound < saved.lowerBound && saved.lowerBound < wiped.lowerBound)
    }

    // MARK: her first words and the check-in, on the iPhone

    func decide(_ ledger: SpeaksFirstLedger, now: Date) -> SpeaksFirstDecision {
        SpeaksFirstPlan.decide(now: now, calendar: cal, settings: AmikaSettings(), ledger: ledger, thread: nil,
                               macCounts: false, eventLines: true, afterFlag: .checkIn)
    }

    /// The reviewer's case: said at 21:00 with the iPhone off, told at 23:30 with Amika closed on the Watch.
    @Test func herMorningLineIsTakenBackAndTheCheckInTakesItsPlace() {
        let center = FakeCenter(), book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        book.book(SpeaksFirstBooking(identifier: "made-up-morning", kind: .morning, fireDate: at(2026, 12, 8, 7, 10), hers: true, text: "made up"),
                  now: at(2026, 12, 7, 18, 0))
        center.pending["made-up-morning"] = "made up"
        let said = at(2026, 12, 7, 21, 0), told = at(2026, 12, 7, 23, 30)
        #expect(book.flaggedOnWatch(Self.flag("w", said), at: told, calendar: cal))
        #expect(center.pending.isEmpty, "her 07:10 line does not ring")
        #expect(book.ledger.careHold && book.ledger.lastFlaggedAt == said && book.ledger.episodeStart == said)
        #expect(book.flagTold("w") && !book.flagTold("other"))
        let slots = decide(book.ledger, now: told).slots
        #expect(slots.map(\.kind) == [.checkIn] && slots.first?.fireDate == at(2026, 12, 8, 7, 10))
        #expect(!book.flaggedOnWatch(Self.flag("w", said), at: at(2026, 12, 8, 9, 0), calendar: cal), "a copy")
    }

    @Test func toldTheNextDayItStillBooksOneAndAVeryOldOneBeginsNow() {
        var ledger = SpeaksFirstLedger()
        let changed = ledger.flaggedOnWatch(Self.flag("w", at(2026, 12, 7, 21, 0)), at: at(2026, 12, 8, 12, 0), calendar: cal)
        #expect(changed && ledger.careHold && ledger.lastFlaggedAt == at(2026, 12, 7, 21, 0))
        #expect(decide(ledger, now: at(2026, 12, 8, 12, 1)).slots.map(\.kind) == [.checkIn])
        var old = SpeaksFirstLedger()
        let now = at(2026, 12, 12, 12, 0)
        old.flaggedOnWatch(Self.flag("w", at(2026, 12, 7, 21, 0)), at: now, calendar: cal)
        #expect(old.lastFlaggedAt == now && old.careHold, "unseen until now: its episode is not over before it began")
        #expect(decide(old, now: now).slots.map(\.fireDate) == [at(2026, 12, 13, 7, 10)])
        var ahead = SpeaksFirstLedger()
        ahead.flaggedOnWatch(Self.flag("w", now.addingTimeInterval(600)), at: now, calendar: cal)
        #expect(ahead.lastFlaggedAt == now, "a Watch clock ahead of the iPhone's")
        let copy = ahead.flaggedOnWatch(Self.flag("w", now.addingTimeInterval(600)), at: now.addingTimeInterval(300), calendar: cal)
        #expect(!copy && ahead.lastFlaggedAt == now, "its copy is no later flag")
    }

    @Test func aLaterFlagsEpisodeStandsAndARungCheckInWasThisFlagsToo() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 22, 0), calendar: cal)
        let earlier = ledger.flaggedOnWatch(Self.flag("w", at(2026, 12, 7, 21, 0)), at: at(2026, 12, 7, 23, 0), calendar: cal)
        #expect(!earlier && ledger.lastFlaggedAt == at(2026, 12, 7, 22, 0))

        ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 0), calendar: cal)
        ledger.book(SpeaksFirstBooking(identifier: "c", kind: .checkIn, fireDate: at(2026, 12, 8, 7, 10), hers: false, text: SpeaksFirstCheckIn.text),
                    now: at(2026, 12, 7, 15, 1))
        ledger.flaggedOnWatch(Self.flag("w", at(2026, 12, 7, 21, 0)), at: at(2026, 12, 8, 8, 0), calendar: cal)
        #expect(ledger.careHold && ledger.lastFlaggedAt == at(2026, 12, 7, 21, 0))
        #expect(!decide(ledger, now: at(2026, 12, 8, 8, 1)).slots.contains { $0.kind == .checkIn }, "it rang 10 hours after these words: no second one")
    }

    /// A flag here at 15:00 and one said on the Watch any time before the check-in rings, told any time: one check-in in all.
    @Test func twoFlagsNeverRingTwoMornings() {
        let first = at(2026, 12, 7, 15, 0)
        func plan(_ ledger: inout SpeaksFirstLedger, _ now: Date) {
            for slot in decide(ledger, now: now).slots where slot.kind == .checkIn {
                ledger.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: false,
                                               text: SpeaksFirstCheckIn.text), now: now)
            }
        }
        var after = 0
        for phrase in [true, false] {
            for said in stride(from: 1800.0, to: 16 * 3600, by: 1800) {
                for wait in stride(from: 60.0, to: 30 * 3600, by: 3600) {
                    var ledger = SpeaksFirstLedger()
                    ledger.turnEnded(.flagged, at: first, calendar: cal)
                    plan(&ledger, first)
                    let spoken = first.addingTimeInterval(said), told = spoken.addingTimeInterval(wait)
                    ledger.flaggedOnWatch(Self.flag("w", spoken, phrase: phrase), at: told, calendar: cal)
                    ledger.cancelPending(at: told)
                    plan(&ledger, told)
                    let rings = ledger.bookings.filter { $0.kind == .checkIn }.map(\.fireDate)
                    let what: Comment = "phrase \(phrase), said \(spoken), told \(told): \(rings)"
                    let enough = spoken.addingTimeInterval(6 * 3600)
                    #expect(rings.filter { $0 >= enough }.count == 1, what)
                    // one sooner is only the iPhone's own flag's, rung before this one was told: a ring cannot be taken back
                    let sooner = rings.filter { $0 < enough }
                    #expect(sooner.isEmpty || sooner == [at(2026, 12, 8, 7, 10)] && told >= sooner[0], what)
                    after += sooner.count
                    #expect(ledger.careEpisode(at: told, calendar: cal) || told >= at(2026, 12, 9, 7, 10), what)
                }
            }
        }
        #expect(after > 0 && after < 1920 / 2, "\(after)")
        print("CHECK-IN two flags: \(after) of 1920 told after an earlier flag's check-in rang within 6 hours of the words")
    }

    /// One rule for a flag of the iPhone's and one the Watch told, at every quarter of an hour of a day.
    @Test func theIPhonesFlagAndAToldOneWaitTheSameSixHours() throws {
        for step in 0..<96 {
            let said = at(2026, 12, 7, 0, 0).addingTimeInterval(Double(step) * 900)
            var here = SpeaksFirstLedger(), there = SpeaksFirstLedger()
            here.turnEnded(.flagged, at: said, calendar: cal)
            there.flaggedOnWatch(Self.flag("w", said), at: said.addingTimeInterval(60), calendar: cal)
            let ring = try #require(decide(here, now: said).slots.first { $0.kind == .checkIn }?.fireDate)
            #expect(decide(there, now: said.addingTimeInterval(60)).slots.map(\.fireDate) == [ring], "\(said)")
            let hours = ring.timeIntervalSince(said) / 3600
            #expect(hours >= 6 && hours < 30 && ring == MemoryStore.careEnds(flaggedAt: said, calendar: cal), "\(said): \(hours)")
        }
    }

    /// Words at 05:00, an earlier flag's check-in at 07:10, told at 08:00: that ring was not theirs. Even once they have
    /// talked again, the morning after still comes, and the early ring neither ends nor answers their episode.
    @Test func aRingTooSoonAfterTheWordsIsNotEnough() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 0), calendar: cal)
        ledger.book(SpeaksFirstBooking(identifier: "c", kind: .checkIn, fireDate: at(2026, 12, 8, 7, 10), hers: false, text: SpeaksFirstCheckIn.text),
                    now: at(2026, 12, 7, 15, 1))
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 7, 30), calendar: cal)
        #expect(!ledger.careEpisode(at: at(2026, 12, 8, 7, 31), calendar: cal), "answered")
        let changed = ledger.flaggedOnWatch(Self.flag("w", at(2026, 12, 8, 5, 0)), at: at(2026, 12, 8, 8, 0), calendar: cal)
        #expect(changed && ledger.careEpisode(at: at(2026, 12, 8, 8, 0), calendar: cal))
        #expect(!ledger.askDue(at: at(2026, 12, 8, 8, 0), calendar: cal))
        #expect(decide(ledger, now: at(2026, 12, 8, 8, 1)).slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)])
    }

    /// Said after the check-in rang: these words have had none.
    @Test func aCheckInThatRangBeforeTheWordsIsNotThisFlags() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 0), calendar: cal)
        ledger.book(SpeaksFirstBooking(identifier: "c", kind: .checkIn, fireDate: at(2026, 12, 8, 7, 10), hers: false, text: SpeaksFirstCheckIn.text),
                    now: at(2026, 12, 7, 15, 1))
        let changed = ledger.flaggedOnWatch(Self.flag("w", at(2026, 12, 8, 7, 11)), at: at(2026, 12, 8, 8, 0), calendar: cal)
        #expect(changed)
        #expect(decide(ledger, now: at(2026, 12, 8, 8, 1)).slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)])
    }

    /// Written by ba3350b9e, with the told flags as bare ids: the hold and the check-in are still known, and so is the turn.
    @Test func aLedgerThatHeldOnlyTheIdsStillReads() throws {
        var ledger = SpeaksFirstLedger()
        ledger.flaggedOnWatch(Self.flag("w", at(2026, 12, 7, 21, 0)), at: at(2026, 12, 7, 23, 0), calendar: cal)
        var stored = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(ledger)) as? [String: Any])
        #expect((stored["watchFlags"] as? [[String: Any]])?.first?["id"] as? String == "w", "today's shape")
        stored["watchFlags"] = ["v", "w"]
        let defaults = MemoryDefaults()
        defaults.set(try JSONSerialization.data(withJSONObject: stored), forKey: SpeaksFirstBook.ledgerKey)
        let book = SpeaksFirstBook(defaults: defaults, notifier: FakeCenter())
        #expect(book.ledger.careHold && book.ledger.lastFlaggedAt == ledger.lastFlaggedAt && book.ledger.startedAt == ledger.startedAt)
        #expect(book.ledger.watchFlags?.map(\.id) == ["v", "w"] && book.ledger.flagTold("v", care: Self.phraseCard))
        #expect(!book.flaggedOnWatch(Self.flag("w", at(2026, 12, 7, 21, 0)), at: at(2026, 12, 8, 9, 0), calendar: cal), "a copy")
        // and what it writes next is today's shape
        book.update { $0.lastClearAt = nil }
        #expect(book.ledger.watchFlags?.count == 2 && book.ledger.careHold)
    }

    @Test func theLast64ToldTurnsAreKnown() {
        var ledger = SpeaksFirstLedger()
        let start = at(2026, 12, 7, 9, 0)
        for i in 0..<70 {
            let said = start.addingTimeInterval(Double(i) * 60)
            ledger.flaggedOnWatch(Self.flag("w\(i)", said), at: said, calendar: cal)
        }
        #expect(ledger.watchFlags?.map(\.id) == (6..<70).map { "w\($0)" })
    }

    /// The kept turn comes in the night, and the iPhone's own read flags it again: by its id at the door, and without one
    /// from the backups.
    @Test func theTurnsOwnFlagMovesNothingWhenItComesAndAnyOtherFlagDoes() throws {
        let center = FakeCenter(), book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        let said = at(2026, 12, 7, 21, 0), told = at(2026, 12, 7, 23, 30), came = at(2026, 12, 8, 1, 0)
        book.flaggedOnWatch(Self.flag("w", said), at: told, calendar: cal)
        let slot = try #require(decide(book.ledger, now: told).slots.first)
        book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: false, text: SpeaksFirstCheckIn.text), now: told)
        center.pending[slot.identifier] = SpeaksFirstCheckIn.text

        var clock = SpeaksFirstDoorClock()
        clock.toldTurnBegins("w", at: came)
        #expect(clock.toldTurn(at: came.addingTimeInterval(20)) == "w" && clock.toldTurn(at: came.addingTimeInterval(-1)) == nil)
        #expect(book.ledger.flagTold("w", care: Self.phraseCard) && book.ledger.flagTold("w", care: Self.card) && book.ledger.flagTold("w", care: nil))
        book.turnEnded(.flagged, at: came, counted: false, told: true, calendar: cal)
        book.turnEnded(.flagged, at: came.addingTimeInterval(1), told: true, calendar: cal)
        #expect(book.ledger.lastFlaggedAt == said && center.pending[slot.identifier] != nil, "the check-in stays at 07:10")
        #expect(book.ledger.counts.flagged == 1, "and the turn is counted once")

        clock.toldTurnEnds("w", at: came.addingTimeInterval(60))
        let other = came.addingTimeInterval(61)
        #expect(clock.toldTurn(at: other) == nil && !book.ledger.flagTold("other", care: Self.phraseCard))
        book.turnEnded(.flagged, at: other, calendar: cal)
        #expect(book.ledger.lastFlaggedAt == other && center.pending.isEmpty, "new words of theirs are a new flag")
    }

    // MARK: a flag only the model gave (F-crisis-27802): care-after's own rule, told late

    /// Whatever the iPhone does at once with such a flag, it does with the Watch's, from when it was said.
    @Test func aToldFlagDoesWhatTheSameFlagDoesOnTheIPhone() {
        let said = at(2026, 12, 7, 21, 0), told = at(2026, 12, 7, 23, 30)
        for (phrase, care) in [(true, Self.phraseCard), (false, Self.card)] {
            var here = SpeaksFirstLedger(), watch = SpeaksFirstLedger()
            here.turnEnded(.flagged, at: said, counted: false, turnOnly: !care.startsEpisode, fixedLine: care.answersWithTheFixedLine,
                           turn: "w", calendar: cal)
            watch.flaggedOnWatch(Self.flag("w", said, phrase: phrase), at: told, calendar: cal)
            watch.watchFlags = nil
            #expect(watch == here, "phrase \(phrase)")
            #expect(watch.startedEpisode(at: told, calendar: cal) == phrase && watch.modelOnly == !phrase && watch.careHold)
        }
    }

    @Test func aPhraseFlagOnATurnTheWatchToldByItsModelOnlyIsNotSwallowed() {
        let center = FakeCenter(), book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        let said = at(2026, 12, 7, 21, 0), told = at(2026, 12, 7, 21, 30), came = at(2026, 12, 7, 22, 0)
        book.flaggedOnWatch(Self.flag("w", said, phrase: false), at: told, calendar: cal)
        #expect(!book.ledger.startedEpisode(at: told, calendar: cal))
        #expect(book.ledger.flagTold("w", care: Self.card), "the model's again: told already")
        #expect(!book.ledger.flagTold("w", care: Self.phraseCard) && !book.ledger.flagTold("w", care: nil), "no notice: the phrases flagged")
        book.turnEnded(.flagged, at: came, turn: "w", told: book.ledger.flagTold("w", care: Self.phraseCard), calendar: cal)
        #expect(book.ledger.startedEpisode(at: came, calendar: cal) && !book.ledger.modelOnly)
        #expect(decide(book.ledger, now: came).slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10)])
        // told again by the Watch, as the phrases' this time: the same
        var ledger = SpeaksFirstLedger()
        ledger.flaggedOnWatch(Self.flag("w", said, phrase: false), at: told, calendar: cal)
        #expect(ledger.watchFlags?.count == 1)
        let earlier = ledger.flaggedOnWatch(Self.flag("w", said), at: came, calendar: cal)
        #expect(earlier && ledger.startedEpisode(at: came, calendar: cal) && ledger.watchFlags?.count == 1)
    }

    @Test func aLaterModelOnlyFlagCoversNoPhraseFlagSaidBeforeIt() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 22, 0), turnOnly: true, fixedLine: false, turn: "here", calendar: cal)
        let model = ledger.flaggedOnWatch(Self.flag("m", at(2026, 12, 7, 21, 0), phrase: false), at: at(2026, 12, 7, 23, 0), calendar: cal)
        #expect(!model && !ledger.startedEpisode(at: at(2026, 12, 7, 23, 0), calendar: cal))
        let phrase = ledger.flaggedOnWatch(Self.flag("p", at(2026, 12, 7, 21, 0)), at: at(2026, 12, 7, 23, 0), calendar: cal)
        #expect(phrase && ledger.startedEpisode(at: at(2026, 12, 7, 23, 0), calendar: cal) && !ledger.modelOnly)
        #expect(decide(ledger, now: at(2026, 12, 7, 23, 0)).slots.map(\.fireDate) == [at(2026, 12, 8, 7, 10)])
    }

    /// An old one is not begun again now, and after a check-in that rang there is no second.
    @Test func aModelOnlyFlagToldLateBeginsNothingNew() {
        let said = at(2026, 12, 7, 21, 0), now = at(2026, 12, 12, 12, 0)
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 9, 0), calendar: cal)
        ledger.flaggedOnWatch(Self.flag("w", said, phrase: false), at: now, calendar: cal)
        #expect(ledger.lastFlaggedAt == said && !ledger.careHold, "they have talked since, read clear")
        ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 0), calendar: cal)
        ledger.book(SpeaksFirstBooking(identifier: "c", kind: .checkIn, fireDate: at(2026, 12, 8, 7, 10), hers: false, text: SpeaksFirstCheckIn.text),
                    now: at(2026, 12, 7, 15, 1))
        ledger.flaggedOnWatch(Self.flag("w", said, phrase: false), at: at(2026, 12, 8, 8, 0), calendar: cal)
        #expect(!decide(ledger, now: at(2026, 12, 8, 8, 1)).slots.contains { $0.kind == .checkIn })
    }

    /// One whose check-in rang days ago is over: it stays where it was said, and no episode begins now.
    @Test func anOldPhraseFlagItsCheckInCoveredBeginsNoEpisodeNow() {
        let said = at(2026, 12, 7, 21, 0), now = at(2026, 12, 12, 12, 0)
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 0), calendar: cal)
        ledger.book(SpeaksFirstBooking(identifier: "c", kind: .checkIn, fireDate: at(2026, 12, 8, 7, 10), hers: false, text: SpeaksFirstCheckIn.text),
                    now: at(2026, 12, 7, 15, 1))
        ledger.flaggedOnWatch(Self.flag("w", said), at: now, calendar: cal)
        #expect(ledger.lastFlaggedAt == said && ledger.startedAt == said)
        #expect(!decide(ledger, now: now).slots.contains { $0.kind == .checkIn })
    }

    // MARK: the apps' wiring, read from their sources (they compile only on macOS)

    @Test func theWatchTellsEveryFlagWhateverBecomesOfTheWords() throws {
        let model = "AmikaWatch/ViewModels/WatchViewModel.swift", store = "AmikaWatch/Services/WatchLoneStore.swift"
        let take = try QuickIdeaCareTests.body(model, "private func takeAlone(")
        #expect(take.contains("store.tellFlag(turn.id, saidAt: turn.at, late)") && take.contains("store.tellFlag(turn.id, saidAt: turn.at, reading)"))
        #expect(!take.contains("if kept { store.tellFlag") && !take.contains("guard kept"))
        let typed = try QuickIdeaCareTests.body(model, "func sendTyped(")
        #expect(typed.contains("WatchLoneStore.shared.tellFlag(talkId, saidAt: saidAt, phrases)") && typed.contains("request.flaggedOnWatch = flag"))
        #expect(try QuickIdeaCareTests.body(model, "func sendKeptTurn()").contains("request.flaggedOnWatch = store.flags.flag(turn.id)"))
        let idea = try QuickIdeaCareTests.body("AmikaWatch/Interaction/QuickIdea.swift", "func arrive(_ text: String)")
        for tell in ["WatchLone.phrases(text))", "saidAt: at.timeIntervalSince1970, late)", "saidAt: at.timeIntervalSince1970, reading)"] {
            #expect(idea.contains(tell), "\(tell)")
        }
        // on disk before it is sent, by the system's own queue, which needs neither app in front
        let tell = try QuickIdeaCareTests.body(store, "func tellFlag(")
        let saved = try #require(tell.range(of: "save()")), sent = try #require(tell.range(of: "sendFlags()"))
        #expect(saved.lowerBound < sent.lowerBound)
        let send = try QuickIdeaCareTests.body(store, "func sendFlags()")
        #expect(send.contains("transferUserInfo(WCMessage.careFlag(flag).dictionary())") && !send.contains("isReachable"))
        #expect(try QuickIdeaCareTests.body(store, "func wipe()").contains("flags = WatchCareFlags()"))
        let source = try QuickIdeaCareTests.source(model)
        #expect(source.contains("case .careFlagAck(let id, _): WatchLoneStore.shared.flagConfirmed(id)"))
        #expect(source.components(separatedBy: "WatchLoneStore.shared.sendFlags()").count == 2)
    }

    @Test func theIPhoneConfirmsAFlagOnlyOnceItIsKeptAndTakesItBeforeItsTurn() throws {
        let model = "AmikaPhone/Models/PhoneModel.swift", source = try QuickIdeaCareTests.source(model)
        let take = try QuickIdeaCareTests.body(model, "private func takeWatchFlag(")
        let forward = take[try #require(take.range(of: "case .forward:")).upperBound...]
        let kept = try #require(forward.range(of: "SpeaksFirstPhone.watchFlagged(flag)"))
        let booked = try #require(forward.range(of: "await SpeaksFirstPhone.planCheckIn()"))
        let said = try #require(forward.range(of: ".careFlagAck("))
        #expect(kept.lowerBound < booked.lowerBound && booked.lowerBound < said.lowerBound)
        #expect(take.contains("case .hold: heldFlags.append(flag)") && source.contains("flags.forEach(takeWatchFlag)"))
        #expect(source.contains("case .careFlag(let flag): takeWatchFlag(flag)"))
        let first = try #require(source.range(of: "if let flag = request.flaggedOnWatch { takeWatchFlag(flag) }"))
        let filed = try #require(source.range(of: "SpeaksFirstPhone.watchTurn(request.id) { await fileDoneOnWatch(request, done) }"))
        let answered = try #require(source.range(of: "await answerText(id: request.id, sessionId: request.sessionId"))
        #expect(first.lowerBound < filed.lowerBound && filed.lowerBound < answered.lowerBound)
        let heart = "AmikaPhone/Interaction/HeartRelay.swift"
        #expect(try QuickIdeaCareTests.source(heart).contains("(turn ?? doorClock.toldTurn(at: date)).map { book.ledger.flagTold($0, care: care) } ?? false"))
        #expect(try QuickIdeaCareTests.source(heart).contains("care.answersWithTheFixedLine, book.ledger.flagTold(turnId, care: care))"))
    }
}
