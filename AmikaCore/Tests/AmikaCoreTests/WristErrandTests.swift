import Foundation
import Testing
@testable import AmikaCore

/// ways-in steps 2 and 3: one tap on the wrist does an errand. The recording's metadata, the Watch's outbox, the
/// iPhone's once-only inbox, the result it sends back (stage, one line, haptic, numbered choices) and the crisis
/// screen first. Made-up words; a fixed clock (R-024).
@Suite("One tap from the wrist")
struct WristErrandTests {
    static let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    static let clock = HandsClock(now: t0, timeZone: TimeZone(identifier: "UTC")!)

    @Test func threeOutcomesFeelDifferent() {
        let haptics = Set(ErrandOutcome.allCases.map(\.haptic))
        #expect(haptics.count == 3)
        #expect(ErrandOutcome.done.stage == .done && ErrandOutcome.needsYou.stage == .needsYou && ErrandOutcome.failed.stage == .blocked)
        #expect(Set(ErrandStage.allCases.map(\.title)).count == ErrandStage.allCases.count)
        #expect(ErrandStage.allCases.filter(\.settled) == [.needsYou, .done, .blocked])
    }

    @Test func aRecordingsMetadataRoundTripsAndNamesNoPath() {
        let c = ErrandCapture(id: "A1B2-C3", createdAt: Self.t0, seconds: 4.5, sampleRate: 16_000)
        #expect(ErrandCapture(metadata: c.metadata) == c)
        #expect(c.fileName == "errand-A1B2-C3.wav")
        var bad = c.metadata
        bad["id"] = "../../Library/x"
        #expect(ErrandCapture(metadata: bad) == nil)
        bad = c.metadata
        bad["sample_rate"] = 1_000_000.0
        #expect(ErrandCapture(metadata: bad) == nil)
        bad = c.metadata
        bad["type"] = "quick_idea"
        #expect(ErrandCapture(metadata: bad) == nil)
        #expect(ErrandCapture(createdAt: Self.t0, seconds: 99, sampleRate: 16_000).seconds == ErrandCapture.maxSeconds)
        #expect(!ErrandCapture(createdAt: Self.t0, seconds: 0.2, sampleRate: 16_000).holdsSpeech)
    }

    @Test func recordingsWaitOnTheWatchUntilTheirResultComes() {
        var box = ErrandOutbox()
        #expect(box.waitingLine == nil)
        let first = ErrandCapture(id: "e0", createdAt: Self.t0, seconds: 2, sampleRate: 16_000)
        let added = box.add(first), again = box.add(first)
        #expect(added == nil && again == nil && box.pending.count == 1)
        #expect(box.waitingLine == "1 errand waiting for iPhone")
        for i in 1...ErrandOutbox.capacity {
            let dropped = box.add(ErrandCapture(id: "e\(i)", createdAt: Self.t0, seconds: 2, sampleRate: 16_000))
            #expect(dropped == (i == ErrandOutbox.capacity ? first : nil))
        }
        let settled = box.settle("e3"), twice = box.settle("e3")
        #expect(settled?.id == "e3" && twice == nil)
        #expect(box.pending.count == ErrandOutbox.capacity - 1)
    }

    /// review-53 MUST 2: an errand runs once; a resend while it runs is left to the run; a resend after it settled gets
    /// the same result again (so the Watch deletes its copy); one that never ran runs when it comes again.
    @Test func theIPhoneRunsARecordingOnceAndAnswersAResend() throws {
        var inbox = ErrandInbox()
        let t = Self.t0.timeIntervalSince1970
        #expect(inbox.arrive("a", now: t) == .new)
        #expect(inbox.arrive("a", now: t + 1) == .running)
        let done = ErrandResultPush(id: "a", stage: .done, outcome: .done, line: "Okay.", timestamp: t + 2)
        inbox.settle(done)
        #expect(inbox.arrive("a", now: t + 3) == .settled(done))
        // Not ready to run (the app's model not made yet): forgotten, and it runs when it comes again.
        #expect(inbox.arrive("b", now: t) == .new)
        inbox.abandon("b")
        #expect(inbox.arrive("b", now: t + 1) == .new)
        // Saved and read back after a relaunch: the settled result stays, a run in progress does not.
        let saved = try JSONDecoder().decode(ErrandInbox.self, from: JSONEncoder().encode(inbox))
        var relaunched = saved
        #expect(relaunched.arrive("a", now: t + 4) == .settled(done))
        #expect(relaunched.arrive("b", now: t + 4) == .new)
        // Kept for the Watch's longest wait, then forgotten; at most `kept` of them.
        #expect(relaunched.arrive("a", now: t + 2 + ErrandOutbox.maxAge + 1) == .new)
        for i in 0..<(ErrandInbox.kept + 1) {
            inbox.settle(ErrandResultPush(id: "n\(i)", stage: .done, outcome: .done, line: "", timestamp: t))
        }
        #expect(inbox.arrive("n0", now: t) == .new && inbox.arrive("n1", now: t) != .new)
    }

    /// review-53 MUST 2: no recording waits on the Watch for good: past a day it is deleted unsent.
    @Test func aRecordingWaitsADayAtMost() {
        var box = ErrandOutbox()
        box.add(ErrandCapture(id: "old", createdAt: Self.t0, seconds: 2, sampleRate: 16_000))
        box.add(ErrandCapture(id: "new", createdAt: Self.t0.addingTimeInterval(3600), seconds: 2, sampleRate: 16_000))
        #expect(box.expire(now: Self.t0.addingTimeInterval(ErrandOutbox.maxAge)).isEmpty)
        let gone = box.expire(now: Self.t0.addingTimeInterval(ErrandOutbox.maxAge + 1))
        #expect(gone.map(\.id) == ["old"] && box.pending.map(\.id) == ["new"])
        // A clock set back a long way: dated far ahead, it goes too.
        #expect(box.expire(now: Self.t0.addingTimeInterval(-ErrandOutbox.maxAge * 2)).map(\.id) == ["new"])
        #expect(ErrandOutbox.expiredLine(1).hasPrefix("1 errand") && ErrandOutbox.expiredLine(2).hasPrefix("2 errands"))
    }

    @Test func theResultTravelsOverWatchConnectivity() {
        let push = ErrandResultPush(id: "e1", stage: .needsYou, outcome: .needsYou, line: "Which one?",
                                    choices: [ErrandChoice(label: "1. Yes", reply: "yes")], timestamp: 5)
        guard case .errandResult(let got)? = WCMessage(dictionary: WCMessage.errandResult(push).dictionary()) else {
            Issue.record("errand_result did not round-trip"); return
        }
        #expect(got == push)
        let care = CareNotice(categories: [.harmToOthers], sources: [], kind: "crisis")
        let flagged = ErrandResultPush(id: "e2", stage: .needsYou, outcome: .needsYou, line: "fixed", care: care, timestamp: 5)
        guard case .errandResult(let back)? = WCMessage(dictionary: WCMessage.errandResult(flagged).dictionary()) else {
            Issue.record("a flagged errand_result did not round-trip"); return
        }
        #expect(back.care && back.careNotice?.categories == [.harmToOthers])
        #expect(WCMessage(dictionary: ["type": "errand_result", "id": "e1", "stage": "sleeping"]) == nil)
        #expect(WCMessage(dictionary: ["type": "errand_result", "stage": "done"]) == nil)
    }

    // MARK: Routing on the iPhone

    func route(_ screen: TurnDoor.Screened?, _ turn: ErrandRouting.Turn?, heard: Bool = true) -> ErrandResultPush {
        ErrandRouting.result(id: "e1", heard: heard, screen: screen, turn: turn,
                             card: CrisisCard.forReply(.init(categories: [.selfHarm], sources: ["phrase"], kind: "crisis"),
                                                       settings: AmikaSettings(), region: "US"), now: 9)
    }

    @Test func aReminderSetIsDoneWithHerLine() {
        let r = route(.clear, .init(line: "Okay. I'll remind you at 4pm to stretch.", kind: .hands, hands: .acted))
        #expect(r.outcome == .done && r.stage == .done && r.line == "Okay. I'll remind you at 4pm to stretch." && !r.care)
        let note = route(.clear, .init(line: "Noted, the made-up locker is 42.", kind: .kept, hands: nil))
        #expect(note.outcome == .done)
    }

    @Test func aFlaggedErrandGetsTheFixedCrisisReplyNeverHerWords() {
        let flagged = TurnDoor.Screened.flagged(CareNotice(categories: [.selfHarm], sources: ["phrase"], kind: "crisis"))
        for turn in [ErrandRouting.Turn(line: "MIND-WORDS", kind: .kept, hands: nil), nil] {
            let r = route(flagged, turn)
            #expect(r.care && r.outcome == .needsYou && !r.line.contains("MIND-WORDS") && r.line.contains("988"))
        }
        // Flagged before anything was heard as words still shows the card (the screen read what was heard).
        #expect(route(flagged, nil, heard: false).care)
    }

    @Test func anUnscreenedOrFailedErrandSaysNothingOfHers() {
        #expect(route(.unknown, .init(line: "MIND-WORDS", kind: .kept, hands: nil)).line == ErrandRouting.unscreened)
        #expect(route(nil, .init(line: "MIND-WORDS", kind: .kept, hands: nil)).outcome == .needsYou)
        #expect(route(.clear, nil).outcome == .failed && route(.clear, nil).line == ErrandRouting.noTurn)
        #expect(route(.clear, nil, heard: false).line == ErrandRouting.heardNothing)
        #expect(route(.clear, .init(line: "x", kind: .fallback, hands: nil)).outcome == .failed)
        let refused = route(.clear, .init(line: HandsLine.notAllowed, kind: .hands, hands: .refused))
        #expect(refused.outcome == .failed && refused.stage == .blocked && refused.line == HandsLine.notAllowed)
        // A switch in AGENT.md that is off: the hands' fixed line, never done.
        let off = route(.clear, .init(line: AgentPolicy.offReply, kind: .hands, hands: .nothing))
        #expect(off.outcome == .needsYou && off.line == AgentPolicy.offReply)
    }

    @Test func aLongLineIsOneLineCutAtAWord() {
        let long = String(repeating: "made up words ", count: 30)
        let r = route(.clear, .init(line: long, kind: .kept, hands: nil))
        #expect(r.line.count <= ErrandResultPush.maxLine && r.line.hasSuffix("…") && !r.line.contains("  "))
    }

    /// review-53 MUST 3: a screen told `unknown` first, then flagged late, puts the card on the wrist, never "in Chat".
    @Test func aLateFlagReachesTheWrist() {
        let care = CareNotice(categories: [.selfHarm], sources: ["model"], kind: "crisis")
        let late = ErrandRouting.screen(first: .unknown, late: .flagged(care))
        let r = route(late, .init(line: "MIND-WORDS", kind: .kept, hands: nil))
        #expect(r.care && r.stage == .needsYou && r.line.contains("988") && !r.line.contains("MIND-WORDS"))
        // No late verdict in time: the words are in Chat, nothing of hers on the wrist.
        #expect(route(ErrandRouting.screen(first: .unknown, late: nil), .init(line: "MIND-WORDS", kind: .kept, hands: nil)).line
                == ErrandRouting.unscreened)
        // A late clear lets her line; a first flag or clear is never changed by a late tell.
        #expect(ErrandRouting.screen(first: .unknown, late: .clear) == .clear)
        #expect(ErrandRouting.screen(first: .flagged(care), late: .clear) == .flagged(care))
        #expect(ErrandRouting.screen(first: .clear, late: .flagged(care)) == .clear)
    }

    /// The app does as the tests above: the late tell reaches the errand, it is waited for, an errand is marked only
    /// once it can run, and its result is kept before it goes; choices come from the hands' state.
    @Test func theAppsErrandRunIsThis() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let run = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneWristErrands.swift"), encoding: .utf8)
        let model = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let watch = try String(contentsOf: repo.appendingPathComponent("AmikaWatch/Interaction/WristErrandWatch.swift"), encoding: .utf8)
        let chips = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Views/ChatStatusBar.swift"), encoding: .utf8)
        #expect(run.contains("onLate: { first.late($0); flagged($0) }") && run.contains("await first.settled(within: TurnDoor.lateWait)"))
        #expect(model.contains("if !told.first, let late = lateTells.removeValue(forKey: id) { late(told.result) }"))
        let ready = try #require(run.range(of: "guard let model = PhoneIntentDoor.model else"))
        let arrive = try #require(run.range(of: "switch inbox.arrive(capture.id"))
        #expect(ready.lowerBound < arrive.lowerBound)
        let kept = try #require(run.range(of: "inbox.settle(push)\n        model.errandToWatch(push)"))
        #expect(!kept.isEmpty)
        #expect(run.contains("ErrandChoices.waiting(listed: PhoneHands.shared.slot.asked?.among"))
        #expect(chips.contains("ErrandChoices.waiting(listed: asked?.among"))
        #expect(watch.contains("let old = outbox.expire(now: now)") && watch.contains("expireOld()\n        guard WCSession.isSupported()"))
        #expect(watch.contains("Date().timeIntervalSince(choicesAt) <= ErrandChoices.freshFor"))
    }

    // MARK: Choices

    /// review-53 MUST 4: one button per booking the hands listed, by number only, never split from her line's words.
    @Test func herWhichOneQuestionBecomesNumberedChoices() {
        let n = Self.t0.timeIntervalSince1970
        // Names that hold the list's own separator: "buy milk; eggs" read from the text made four choices.
        let reminders = [HandsBooking(id: "r0", kind: .reminder, fireAt: n + 3600, text: "buy milk; eggs"),
                         HandsBooking(id: "r1", kind: .reminder, fireAt: n + 7200, text: "call Sam"),
                         HandsBooking(id: "r2", kind: .reminder, fireAt: n + 9000, text: "2. eggs; and 3 more")]
        let reply = HandsTimer.askWhich(reminders, kind: .reminder, clock: Self.clock, lead: "You have 3 reminders")
        #expect(reply.listed == ["r0", "r1", "r2"])
        let choices = ErrandChoices.waiting(listed: reply.listed, confirming: false)
        #expect(choices.map(\.label) == ["1.", "2.", "3."])
        #expect(choices.map(\.reply) == ["the first one", "the second one", "the third one"])
        // Each tap picks exactly that booking, by the ids she listed.
        for (i, c) in choices.enumerated() {
            let answer = HandsCancelParse.answer(c.reply, kind: .reminder, spoken: reply.listed, listed: reminders, clock: Self.clock)
            guard case .pick(let picked) = answer else { Issue.record("\(c.reply) picked nothing"); continue }
            #expect(picked.map(\.id) == [reminders[i].id], "\(c.reply)")
        }
        #expect(ErrandChoices.which(count: 9).count == ErrandChoices.most)
        #expect(ErrandChoices.which(count: 1).isEmpty && ErrandChoices.waiting(listed: ["one"], confirming: false).isEmpty)
    }

    @Test func herYesOrNoQuestionBecomesTwoChoices() {
        #expect(ErrandChoices.waiting(listed: nil, confirming: true).map(\.reply) == ["yes", "no"])
        let r = ErrandRouting.result(id: "e1", heard: true, screen: .clear, turn: .init(line: "Cancel both? Say yes or no.", kind: .hands, hands: .asked),
                                     card: nil, choices: ErrandChoices.yesNo, now: 9)
        #expect(r.outcome == .needsYou && r.choices.count == 2)
    }

    /// Nothing the hands wait for, nothing to tap, whatever her line says.
    @Test func herOwnWordsNeverBecomeChoices() {
        #expect(ErrandChoices.waiting(listed: nil, confirming: false).isEmpty)
        for line in ["Which one should I cancel?", "You have 2 timers: a; b. Which one should I cancel?",
                     "Say yes to cancel both, or no to keep them."] {
            let r = route(.clear, .init(line: line, kind: .hands, hands: .asked))
            #expect(r.choices.isEmpty, "\(line)")
        }
    }

    // MARK: Stopping by itself, and the control's request

    @Test func theRecordingStopsAfterTheyGoQuiet() {
        var stop = ErrandSilenceStop()
        var t = 0.0
        for level in [-60.0, -30, -25, -30, -50, -55, -55, -55, -55, -55, -55, -55, -55] {
            t += 0.2
            let v = stop.add(level: level, elapsed: t)
            if case .stop(let heard) = v {
                #expect(heard && t >= 0.8 + ErrandSilenceStop.quietFor - 0.001, "\(t)")
                return
            }
        }
        Issue.record("never stopped")
    }

    @Test func nothingSaidStopsWithNoSpeechAndALongErrandIsCut() {
        var quiet = ErrandSilenceStop()
        let q1 = quiet.add(level: -70, elapsed: 1), q2 = quiet.add(level: -70, elapsed: ErrandSilenceStop.waitForSpeech)
        #expect(q1 == .keepGoing && q2 == .stop(heardSpeech: false))
        var talker = ErrandSilenceStop()
        let t1 = talker.add(level: -20, elapsed: 1), t2 = talker.add(level: -20, elapsed: ErrandCapture.maxSeconds)
        #expect(t1 == .keepGoing && t2 == .stop(heardSpeech: true))
    }

    @Test func theControlsRequestIsTakenOnceWhileFresh() {
        let defaults = UserDefaults(suiteName: "errand-mailbox-\(UUID().uuidString)")!
        let box = ErrandRequestMailbox(defaults: defaults)
        #expect(!box.take(now: Self.t0))
        box.request(now: Self.t0)
        #expect(box.take(now: Self.t0.addingTimeInterval(5)) && !box.take(now: Self.t0.addingTimeInterval(6)))
        box.request(now: Self.t0)
        #expect(!box.take(now: Self.t0.addingTimeInterval(ErrandRequestMailbox.freshFor + 1)))
    }
}
