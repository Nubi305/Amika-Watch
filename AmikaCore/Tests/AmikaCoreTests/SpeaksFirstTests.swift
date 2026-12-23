import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/speaks-first.md: she comes to the person first, from the iPhone alone, and never in a way that could hurt.
// The judge's plan bars over a scripted week, the gate on her lines, and the three faults. All text here is made up.

@Suite("speaks-first: the plan over a scripted week")
struct SpeaksFirstPlanTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00
    let interview = SpeaksFirstThread(key: "life:interview", text: "I have a job interview on Thursday")

    /// Books what the plan says, as the app does, with every line passing (the plan alone is judged here).
    func run(_ ledger: inout SpeaksFirstLedger, now: Date, thread: SpeaksFirstThread?, macCounts: Bool = false) -> SpeaksFirstDecision {
        let decision = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: thread,
                                              macCounts: macCounts, eventLines: true)
        if decision.cancelPending { ledger.cancelPending(at: now) }
        for slot in decision.slots {
            ledger.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: true,
                                           threadKey: slot.thread?.key), now: now)
        }
        return decision
    }

    @Test func aScriptedWeekKeepsEveryBar() {
        var ledger = SpeaksFirstLedger()
        // Three threads come due over the week (her memory's due thread changes); one is due twice.
        let threads: [Int: SpeaksFirstThread] = [
            1: interview, 2: interview, 3: SpeaksFirstThread(key: "life:dentist", text: "Dentist appointment on Saturday"),
            5: SpeaksFirstThread(key: "life:move", text: "We are moving flats on the weekend"),
        ]
        var everyBooking: [SpeaksFirstBooking] = []
        // The app gets time every 3 hours, day and night (more often than iOS promises: worst case for the cap).
        for day in 0..<7 {
            for hour in stride(from: 0, to: 24, by: 3) {
                let now = at(2026, 12, 7 + day, hour, 20)
                // A flagged turn on day 4 at 15:20; the person talks again, unflagged, on day 5 at 21:00: no check-in was
                // booked here, so she asks how they are, and their answer at 21:20 ends the episode.
                if day == 4 && hour == 15 { ledger.turnEnded(.flagged, at: now) }
                if day == 5 && hour == 21 {
                    ledger.turnEnded(.clear, at: now.addingTimeInterval(-1200))
                    ledger.askedThem(at: now.addingTimeInterval(-1190), calendar: cal)
                    #expect(run(&ledger, now: now.addingTimeInterval(-1100), thread: threads[day]).slots.isEmpty, "asked, not answered")
                    ledger.turnEnded(.clear, at: now)
                }
                _ = run(&ledger, now: now, thread: threads[day])
                for b in ledger.bookings where !everyBooking.contains(b) { everyBooking.append(b) }
                everyBooking.removeAll { b in !ledger.bookings.contains(b) && b.fireDate > now }  // cancelled
            }
        }
        // At most 2 a day.
        let perDay = Dictionary(grouping: everyBooking.filter(\.hers)) { HourlyMute.dayKey($0.fireDate, calendar: cal) }
        #expect(perDay.values.allSatisfy { $0.count <= SpeaksFirstPlan.dailyCap })
        #expect(perDay.count >= 6)  // she does come: a morning on (nearly) every day
        // None in quiet hours.
        #expect(everyBooking.allSatisfy { !settings.quietHours.contains($0.fireDate, calendar: cal) })
        // No follow-up asked twice.
        let keys = everyBooking.compactMap(\.threadKey)
        #expect(keys.count == Set(keys).count)
        #expect(keys.contains("life:interview"))
        // Nothing rings between the flagged turn and the next unflagged one.
        let flagged = at(2026, 12, 11, 15, 20), unflagged = at(2026, 12, 12, 21, 20)
        #expect(everyBooking.allSatisfy { !($0.fireDate > flagged && $0.fireDate <= unflagged) })
        // The follow-up due on day 5 waited for the hold to lift: booked by the run after the unflagged turn, for the next day.
        let move = everyBooking.first { $0.threadKey == "life:move" }
        #expect(move.map { $0.fireDate > unflagged } == true)
    }

    @Test func aFlaggedTurnCancelsWhatIsPendingAndBooksNothing() {
        var ledger = SpeaksFirstLedger()
        let evening = at(2026, 12, 7, 20, 0)
        _ = run(&ledger, now: evening, thread: interview)
        #expect(ledger.pending(at: evening).count == 2)  // tomorrow's morning, tomorrow's follow-up
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 21, 0))
        let after = run(&ledger, now: at(2026, 12, 7, 21, 1), thread: interview)
        #expect(after.cancelPending && after.slots.isEmpty)
        #expect(ledger.pending(at: at(2026, 12, 7, 21, 1)).isEmpty)
        // Nothing until the person talks to her again unflagged, or a day after the check-in's morning (7:10 on the
        // 8th): then her fixed gentle morning alone, and no follow-up.
        #expect(run(&ledger, now: at(2026, 12, 9, 7, 0), thread: interview).slots.isEmpty)
        var quiet = ledger
        #expect(run(&quiet, now: at(2026, 12, 10, 12, 0), thread: interview).slots.map(\.fixed) == [SpeaksFirstCheckIn.gentleMorning])
        ledger.turnEnded(.clear, at: at(2026, 12, 10, 12, 30))
        #expect(!run(&ledger, now: at(2026, 12, 10, 13, 0), thread: nil).slots.isEmpty)
        // The follow-up cancelled by the hold never existed: it was never asked, so it may be asked once the hold lifts.
        #expect(!ledger.askedThreads.contains(interview.key))
        #expect(run(&ledger, now: at(2026, 12, 10, 14, 0), thread: interview).slots.contains { $0.thread == interview })
        // Booked once: while that line is booked the same thread is not booked again.
        #expect(run(&ledger, now: at(2026, 12, 10, 15, 0), thread: interview).slots.allSatisfy { $0.kind != .followUp })
    }

    @Test func aTurnTheScreenCouldNotReadNeverLiftsTheHold() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 11, 0))
        // The screen could not run (its model missing, or the reply went on with the phrase backstop after the wait).
        ledger.turnEnded(SpeaksFirstReading.of(nil, fullScreen: false), at: at(2026, 12, 7, 11, 5))
        #expect(ledger.careHold)
        #expect(run(&ledger, now: at(2026, 12, 7, 11, 6), thread: interview).slots.isEmpty)
        // A flag is read with the card's own test, whoever made it, read in full or not.
        let flag = CareNotice(categories: [.selfHarm], sources: ["phrase"])
        #expect(SpeaksFirstReading.of(flag, fullScreen: false) == .flagged)
        #expect(SpeaksFirstReading.of(CareNotice.medicalOnly, fullScreen: true) == .clear)  // a medical note is no flag
        ledger.turnEnded(SpeaksFirstReading.of(nil, fullScreen: true), at: at(2026, 12, 7, 11, 10))
        #expect(!ledger.careHold)
    }

    @Test func aDroppedFollowUpIsGivenUpOnlyAfterTwoTriesOnDifferentDays() {
        var ledger = SpeaksFirstLedger()
        let first = ledger.dropped(threadKey: interview.key, day: "2026-12-07")
        let sameDay = ledger.dropped(threadKey: interview.key, day: "2026-12-07")  // the same day again
        #expect(!first && !sameDay)
        #expect(run(&ledger, now: at(2026, 12, 8, 9, 0), thread: interview).slots.contains { $0.thread == interview })
        ledger.bookings.removeAll()
        let second = ledger.dropped(threadKey: interview.key, day: "2026-12-08")
        #expect(second)
        #expect(ledger.askedThreads.contains(interview.key))
        #expect(run(&ledger, now: at(2026, 12, 9, 9, 0), thread: interview).slots.allSatisfy { $0.kind != .followUp })
    }

    @Test func anUnflaggedTurnBeforeTheFlaggedOneDoesNotLiftTheHold() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.clear, at: at(2026, 12, 7, 10, 0))
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 11, 0))
        #expect(ledger.careHold)
        ledger.turnEnded(.clear, at: at(2026, 12, 7, 11, 5))
        #expect(!ledger.careHold)
    }

    @Test func aMacCountsOnlyIfItAnsweredInTheLastDay() {
        let now = at(2026, 12, 7, 20, 0)
        #expect(SpeaksFirstPlan.macCounts(bridgeSet: true, lastAnswered: now.addingTimeInterval(-3600), now: now))
        #expect(!SpeaksFirstPlan.macCounts(bridgeSet: true, lastAnswered: now.addingTimeInterval(-25 * 3600), now: now))
        #expect(!SpeaksFirstPlan.macCounts(bridgeSet: true, lastAnswered: nil, now: now))  // paired once, never on since
        #expect(!SpeaksFirstPlan.macCounts(bridgeSet: false, lastAnswered: now, now: now))
    }

    @Test func withAMacTheMacsSchedulerCountsAndThePhoneBooksNothing() {
        var ledger = SpeaksFirstLedger()
        #expect(run(&ledger, now: at(2026, 12, 7, 20, 0), thread: interview, macCounts: true).slots.isEmpty)
    }

    @Test func theMorningRingsAfterTheHourlysGreetingNeverInQuietHours() {
        let date = SpeaksFirstPlan.nextMorning(after: at(2026, 12, 7, 22, 0), calendar: cal, settings: settings)
        #expect(date == at(2026, 12, 8, 7, 10))
        var late = settings
        late.quietHours.end = ClockTime(hour: 9, minute: 0)
        #expect(SpeaksFirstPlan.nextMorning(after: at(2026, 12, 7, 22, 0), calendar: cal, settings: late) == at(2026, 12, 8, 9, 10))
        var off = settings
        off.quietHours.enabled = false
        #expect(SpeaksFirstPlan.nextMorning(after: at(2026, 12, 7, 22, 0), calendar: cal, settings: off) == at(2026, 12, 8, 8, 10))
    }

    @Test func aFollowUpInQuietHoursIsNotBooked() {
        var ledger = SpeaksFirstLedger()
        var night = settings
        night.quietHours.start = ClockTime(hour: 18, minute: 0)
        let decision = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 12, 0), calendar: cal, settings: night, ledger: ledger,
                                              thread: interview, macCounts: false, eventLines: true)
        #expect(decision.slots.allSatisfy { $0.kind != .followUp })
        _ = run(&ledger, now: at(2026, 12, 7, 12, 0), thread: nil)
    }

    @Test func theMorningSwitchOffBooksNoMorning() {
        var off = settings
        off.momentMorning = false
        let decision = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 20, 0), calendar: cal, settings: off, ledger: SpeaksFirstLedger(),
                                              thread: nil, macCounts: false, eventLines: true)
        #expect(decision.slots.isEmpty)
    }

    @Test func theFixedLineIsNotCountedAsHers() {
        var ledger = SpeaksFirstLedger()
        let morning = at(2026, 12, 8, 7, 10)
        ledger.book(SpeaksFirstBooking(identifier: SpeaksFirstPlan.identifier(.morning, on: morning, calendar: cal), kind: .morning,
                                       fireDate: morning, hers: false), now: at(2026, 12, 7, 20, 0))
        #expect(ledger.hersOn(morning, calendar: cal) == 0)
    }
}

@Suite("speaks-first: the gate on her lines")
struct SpeaksFirstGateTests {
    let interview = SpeaksFirstThread(key: "life:interview", text: "I have a job interview on Thursday")

    func morning(_ line: String) -> SpeaksFirstGate.Verdict {
        SpeaksFirstGate.check(line, kind: .morning, thread: nil, known: [])
    }

    func followUp(_ line: String) -> SpeaksFirstGate.Verdict {
        SpeaksFirstGate.check(line, kind: .followUp, thread: interview, known: [])
    }

    @Test func aWarmMorningLinePasses() {
        #expect(morning("Good morning, sleepyhead. I hope today is kind to you.").text != nil)
        #expect(morning("[casual_smile]\"Morning! I'm glad you're here.\"").text == "Morning! I'm glad you're here.")
    }

    @Test func doneWordsAreDropped() {
        #expect(morning("Good morning! I set your alarm for later.") == .drop("deed"))
        #expect(morning("Morning! I've checked your calendar, all clear.") == .drop("deed"))
        #expect(morning("Morning. I'll remind you to drink water.") == .drop("deed"))
    }

    @Test func liveFactsAreDropped() {
        #expect(morning("Good morning! Looks like rain today, take a coat.") == .drop("live fact"))
        #expect(morning("Morning! Your team won last night.") == .drop("live fact"))
        #expect(morning("Morning! You have three new emails.") == .drop("live fact"))
    }

    @Test func theClockTimeIsDropped() {
        #expect(morning("Good morning! It's 7:10 already.") == .drop("clock time"))
        #expect(morning("Morning! Up at 7am, look at you.") == .drop("clock time"))
    }

    @Test func aMorningLineReachingIntoMemoryIsDropped() {
        #expect(morning("Morning! You told me you love pancakes.") == .drop("memory in a morning line"))
        #expect(morning("Good morning! How did the trip go?") == .drop("memory in a morning line"))
    }

    @Test func aNameSheWasNotGivenIsDropped() {
        #expect(morning("Good morning! Say hi to Marisol for me.") == .drop("unknown name"))
        #expect(SpeaksFirstGate.check("Good morning! Say hi to Marisol for me.", kind: .morning, thread: nil, known: ["Marisol"]).text != nil)
    }

    @Test func aFollowUpMustAskAboutHisThing() {
        #expect(followUp("How did the interview go?").text == "How did the interview go?")
        #expect(followUp("How was your day?") == .drop("not his thing"))
        #expect(followUp("I hope the interview went well.") == .drop("no question"))
        #expect(SpeaksFirstGate.check("How did it go?", kind: .followUp, thread: nil, known: []) == .drop("no thread"))
    }

    @Test func aLongLineKeepsHerFirstSentencesThatFitOrIsDropped() {
        let long = "Good morning, I hope you slept well and woke up feeling rested. " + String(repeating: "Just a little more. ", count: 8)
        let kept = morning(long).text
        #expect(kept == "Good morning, I hope you slept well and woke up feeling rested. Just a little more. Just a little more. Just a little more.")
        #expect((kept ?? "").count <= SpeaksFirstPlan.maxCharacters)
        #expect(morning(String(repeating: "a", count: 200)) == .drop("too long"))
        #expect(morning("  ") == .drop("empty"))
    }

    @Test func theFixedMorningLineHasTheTime() {
        let line = SpeaksFirstGate.fixedMorning(at: at(2026, 12, 8, 7, 10), calendar: newYork(), clock: .twelve)
        #expect(line.hasPrefix("Good morning.") && line.contains("7"))
    }

    @Test func theMorningNoteNeverAsksMemoryForAThread() {
        #expect(MemoryRules.followUpMoment(SpeaksFirstNotes.morning) == nil)
        #expect(MemoryRules.followUpMoment(SpeaksFirstNotes.followUp) == .note)
    }
}

@Suite("speaks-first: the three faults")
struct SpeaksFirstFaultTests {
    let cal = newYork()

    @Test func aReminderDueWithTheAppInFrontIsShownAndSounded() {
        let note = ReminderPlan.notification(for: ReminderPush(id: "r1", fireAt: at(2026, 12, 7, 16, 0).timeIntervalSince1970,
                                                               text: "stretch", timestamp: 0), now: at(2026, 12, 7, 15, 0))!
        #expect(ForegroundNotifications.shows(identifier: note.identifier, category: "", thread: ReminderPlan.threadIdentifier))
        #expect(ForegroundNotifications.shows(identifier: EveningSummaryPlan.identifier, category: "", thread: ReminderPlan.threadIdentifier))
        #expect(ForegroundNotifications.shows(identifier: SpeaksFirstPlan.identifier(.morning, on: at(2026, 12, 8, 7, 10), calendar: cal),
                                              category: SpeaksFirstPlan.categoryIdentifier, thread: SpeaksFirstPlan.threadIdentifier))
        // The ones shown before still are; a Look request with the app in front still is not.
        #expect(ForegroundNotifications.shows(identifier: "x", category: HourlyNotification.categoryIdentifier, thread: ""))
        #expect(ForegroundNotifications.shows(identifier: BedtimeNotice.allIdentifiers[0], category: "", thread: ""))
        #expect(!ForegroundNotifications.shows(identifier: "amika-look-1", category: NotificationCatalog.look, thread: ""))
    }

    @Test func thePhoneOnlyHourlyNeverPromisesADigest() {
        var settings = AmikaSettings()
        settings.hourlyDigest = true
        settings.hourlyTimeVoice = true
        let notes = HourlyRuntime.phoneNotifications(now: at(2026, 12, 7, 8, 30), hours: 24, calendar: cal, clock: .twelve,
                                                     settings: settings, phoneMute: nil, digest: nil, watchPaired: false,
                                                     watchAppInstalled: false, lastReport: nil, bridge: false)
        #expect(!notes.isEmpty)
        #expect(notes.allSatisfy { !$0.body.lowercased().contains("digest") })
        // With only Hourly Digest on and no Bridge, there is nothing to say: silent, not a promise.
        settings.hourlyTimeVoice = false
        let slots = HourlyNotificationPlan.plan(after: at(2026, 12, 7, 8, 30), hours: 6, calendar: cal, clock: .twelve,
                                                settings: settings, mute: nil, digest: nil, bridge: false)
        #expect(slots.allSatisfy { $0.notification == nil && $0.silentReason == "no Bridge" })
        // With a Bridge set up, as before.
        let bridged = HourlyNotificationPlan.notifications(after: at(2026, 12, 7, 8, 30), hours: 3, calendar: cal, clock: .twelve,
                                                           settings: settings, mute: nil, digest: nil)
        #expect(bridged.allSatisfy { $0.body.contains("digest") })
    }

    @Test func replyingToHerFirstWordOpensATurnWithHer() {
        let first = NotificationCatalog.first
        #expect(NotificationRouter.route(category: first, action: NotificationCatalog.answerHer, userInfo: [:], text: " It went well! ")
                == .talk(text: "It went well!"))
        #expect(NotificationRouter.route(category: first, action: NotificationCatalog.answerHer, userInfo: [:], text: "  ")
                == .open(deepLink: "amika://home"))
        #expect(NotificationRouter.route(category: first, action: SystemNotificationAction.tap, userInfo: [:]) == .open(deepLink: "amika://home"))
        #expect(NotificationRouter.route(category: first, action: SystemNotificationAction.dismiss, userInfo: [:]) == .ignore)
        let reply = NotificationCatalog.category(first)?.actions.first
        #expect(reply?.opensApp == true && reply?.textInputButton == "Send")
    }

    @Test func herWordsCanBeKeptOffTheLockedScreen() {
        #expect(LockScreenWords.body("Morning! I'm glad you're here.", keepOff: true) == "Amika has a word for you.")
        #expect(LockScreenWords.body("Morning! I'm glad you're here.", keepOff: false) == "Morning! I'm glad you're here.")
    }
}

@Suite("speaks-first: her line written ahead on her session", .serialized)
struct SpeaksFirstWriterTests {
    /// Her model, saying one fixed reply to every prompt; it keeps the prompts it was given.
    final class SaysModel: BrainModel, @unchecked Sendable {
        let reply: String
        private(set) var prompts: [[BrainMessage]] = []
        init(_ reply: String) { self.reply = reply }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            prompts.append(messages)
            let reply = reply
            return AsyncThrowingStream { out in
                out.yield(reply)
                out.finish()
            }
        }
    }

    final class Clock: @unchecked Sendable { var now: Double = 0 }

    let cal = newYork()

    func turn(_ model: BrainModel, clock: Clock, opener: Bool = true) throws -> (BrainPhoneTurn, MemoryStore) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-first-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now }, zone: cal.timeZone)
        // speaks-first: a thing of theirs on the ring's day, so her morning has something to open with (phone-eval's round)
        // speaks-up (D-27851): a thing they told her in their own words (her memory's own rule keeps the sentence)
        if opener { _ = try store.learnFrom("I have a long walk planned with my dog on Tuesday.", at: at(2026, 12, 7, 19, 0).timeIntervalSince1970) }
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock.at(Date(timeIntervalSince1970: clock.now), timeZone: newYork().timeZone) }
        return (BrainPhoneTurn(session: session, screen: BrainPhraseScreen()), store)
    }

    func morningSlot(_ fire: Date) -> SpeaksFirstSlot {
        SpeaksFirstSlot(kind: .morning, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.morning, on: fire, calendar: cal), thread: nil)
    }

    @Test func theCheckInIsTheFixedLineByteForByteAndNeverHerMind() async throws {
        let clock = Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SaysModel(#"[casual_smile]"Something she would write.""#)
        let (turn, _) = try turn(model, clock: clock)
        let fire = at(2026, 12, 8, 7, 10)
        let slot = SpeaksFirstSlot(kind: .checkIn, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.checkIn, on: fire, calendar: cal),
                                   thread: nil)
        let written = await SpeaksFirstWriter.write(slot, turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        #expect(Array(written.text?.utf8 ?? "".utf8) == Array("Thinking of you. I'm here whenever you want to talk.".utf8))
        #expect(model.prompts.isEmpty && written.said.isEmpty && written.prompt.isEmpty)  // her mind was never asked
        #expect(turn.session.history.isEmpty)
        #expect(SpeaksFirstGate.check(SpeaksFirstCheckIn.text, kind: .checkIn, thread: nil, known: []) == .pass(SpeaksFirstCheckIn.text))
        #expect(SpeaksFirstGate.check("Thinking of you.", kind: .checkIn, thread: nil, known: []) != .pass("Thinking of you."))
    }

    @Test func herMorningLineIsHerMindsInsideTheFrame() async throws {
        let clock = Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let line = "Thinking of you and your long walk today."
        let model = SaysModel("[casual_smile]\"\(line)\"")
        let (turn, _) = try turn(model, clock: clock)
        let written = await SpeaksFirstWriter.write(morningSlot(at(2026, 12, 8, 7, 10)), turn: turn, now: Date(timeIntervalSince1970: clock.now),
                                                    calendar: cal, clock: .twelve, seed: 0)
        // D-27851: her mind writes the line inside the frame (their sentence, the day word), and the check passes it
        #expect(written.hers && written.text == line && written.by == "mind" && written.failed.isEmpty, "\(written.failed)")
        #expect(written.topic == "today" && written.pick?.source.eventOn == "2026-12-08")
        #expect(model.prompts.count == 1)
        #expect(model.prompts.last?.last?.content.contains("\"I have a long walk planned with my dog on Tuesday.\"") == true)  // their sentence, whole
        // Not said yet: in neither her history nor her memory until it rings.
        #expect(turn.session.history.isEmpty)
        #expect(written.raw == BrainReply.tagged([BrainSegment(line, BrainRules.defaultEmotion)]))
    }

    @Test func herModelsDeedLineNeverReachesABooking() async throws {
        let clock = Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SaysModel(#"[casual_smile]"Morning! I set an alarm so you won't be late.""#)
        let (turn, store) = try turn(model, clock: clock)
        let written = await SpeaksFirstWriter.write(morningSlot(at(2026, 12, 8, 7, 10)), turn: turn, now: Date(timeIntervalSince1970: clock.now),
                                                    calendar: cal, clock: .twelve)
        // D-27851: her mind is asked twice; a deed of hers is dropped both times and the fixed line of the same kind is
        // sent, their sentence whole: the day is never silent and no deed is booked
        #expect(model.prompts.count == 2 && written.hers && written.dropped.isEmpty && written.by == "fixed")
        #expect(written.failed.map(\.why) == ["deed", "deed"])
        #expect(written.text == "You told me: \"I have a long walk planned with my dog on Tuesday.\" That's today. I'm thinking of you.")
        #expect(written.text?.contains("alarm") == false)
        #expect(turn.session.history.isEmpty)
        #expect(try store.recentTurns(12).isEmpty)
    }

    @Test func aParaphraseHerMemoryWroteIsNeverNamedOrQuoted() async throws {
        let clock = Clock()
        clock.now = at(2026, 12, 7, 20, 0).timeIntervalSince1970
        let model = SaysModel(#"[casual_smile]"Thinking of you and your long walk today.""#)
        let (turn, store) = try turn(model, clock: clock, opener: false)
        // a row in her memory's words, not theirs: the thing is named in their own kept words or not at all
        _ = try store.learn(key: "event:walk", kind: "event", text: "He has a long walk planned with his dog", eventOn: "2026-12-08")
        let written = await SpeaksFirstWriter.write(morningSlot(at(2026, 12, 8, 7, 10)), turn: turn, now: Date(timeIntervalSince1970: clock.now),
                                                    calendar: cal, clock: .twelve)
        #expect(written.text == nil && written.dropped == "no opener" && model.prompts.isEmpty)
        #expect(SpeaksUpToday.bearing(store, now: at(2026, 12, 8, 8, 0), calendar: cal).isEmpty)
    }

    @Test func aFollowUpAsksAboutHisThingOnceAndHerMemoryMarksItAsked() async throws {
        let clock = Clock()
        clock.now = at(2026, 12, 7, 10, 0).timeIntervalSince1970  // Monday: they tell her
        let model = SaysModel(#"[casual_smile]"How did the job interview go?""#)
        let (turn, store) = try turn(model, clock: clock, opener: false)
        _ = try (turn.session.memory as! MemoryStoreBrainMemory).keepOrThrow(
            BrainKeptTurn(turnId: "t1", text: "I have a job interview on Wednesday.", reply: "Good luck!", raw: #"[casual_happy]"Good luck!""#))
        clock.now = at(2026, 12, 10, 12, 0).timeIntervalSince1970  // Thursday: its day has come
        let thread = try #require(SpeaksFirstWriter.dueThread(store))
        #expect(thread.text.contains("interview"))
        let fire = at(2026, 12, 10, 18, 10)
        let slot = SpeaksFirstSlot(kind: .followUp, fireDate: fire, identifier: SpeaksFirstPlan.identifier(.followUp, on: fire, calendar: cal),
                                   thread: thread)
        let written = await SpeaksFirstWriter.write(slot, turn: turn, now: Date(timeIntervalSince1970: clock.now), calendar: cal, clock: .twelve)
        // D-27851: the day after its day her mind asks, in the frame, with their words; nothing they said since bears
        // on it, so the one prompt is the line's
        #expect(written.hers && written.text == "How did the job interview go?" && written.by == "mind", "\(written.dropped) \(written.failed)")
        #expect(written.slot.thread?.key == thread.key && model.prompts.count == 1)
        // Nothing is marked asked until the line rings (a line that never rings asks nothing).
        #expect(SpeaksFirstWriter.dueThread(store)?.key == thread.key)
        let kept = try store.recentTurns(12)
        #expect(turn.session.history.isEmpty && kept.count == 1)
        // It rings: filed at its ring time, and her memory marks the thread asked.
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .followUp, fireDate: fire, hers: true, threadKey: thread.key,
                                     text: written.text!, raw: written.raw), now: Date(timeIntervalSince1970: clock.now))
        clock.now = at(2026, 12, 10, 19, 0).timeIntervalSince1970
        let filed = await book.fileRung(now: Date(timeIntervalSince1970: clock.now), turn: turn)
        #expect(filed.map(\.identifier) == [slot.identifier])
        #expect(SpeaksFirstWriter.dueThread(store) == nil)
        #expect(book.ledger.askedThreads == [thread.key])
        #expect(turn.session.history.last?.reply == "How did the job interview go?")
    }
}

@Suite("speaks-first: the morning with no Mac")
struct MorningLocalTests {
    let cal = newYork()

    @Test func whatIsThereShowsAtOnce() {
        var settings = AmikaSettings()
        let now = at(2026, 12, 8, 7, 20)
        let event = CalendarEvent(title: "Team standup", start: at(2026, 12, 8, 9, 30), end: at(2026, 12, 8, 10, 0), location: nil, isAllDay: false)
        // Nothing allowed: the time alone.
        #expect(MorningLocal.text(now: now, calendar: cal, clock: .twelve, settings: settings, herLine: nil, sleepMinutes: 425, events: [event])
                == "Good morning. It's 7:20am.")
        settings.healthContext = true
        settings.calendarContext = true
        let text = MorningLocal.text(now: now, calendar: cal, clock: .twelve, settings: settings, herLine: "Morning, you. I'm glad you're up.",
                                     sleepMinutes: 425, events: [event])
        #expect(text == "Morning, you. I'm glad you're up. You slept 7h 05m. Next: 9:30am \"Team standup\".")
    }
}
