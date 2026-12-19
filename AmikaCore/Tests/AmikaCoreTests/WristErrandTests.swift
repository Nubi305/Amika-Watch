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

    @Test func theIPhoneRunsARecordingOnce() {
        var inbox = ErrandInbox()
        let once = inbox.first("a"), twice = inbox.first("a")
        #expect(once && !twice)
        for i in 0..<ErrandInbox.kept { _ = inbox.first("n\(i)") }
        let later = inbox.first("a")
        #expect(later)  // long forgotten: a new delivery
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

    // MARK: Choices

    @Test func herWhichOneQuestionBecomesNumberedChoices() {
        let n = Self.t0.timeIntervalSince1970
        let timers = [10.0, 20, 30].enumerated().map { i, m in
            HandsBooking(id: "t\(i)", kind: .timer, fireAt: n + m * 60, text: "", lasts: m * 60)
        }
        let reply = HandsTimer.askWhich(timers, kind: .timer, clock: Self.clock, lead: "You have 3 timers")
        let choices = ErrandChoices.read(reply.text)
        #expect(choices.count == 3, "\(reply.text)")
        #expect(choices.map(\.reply) == ["the first one", "the second one", "the third one"])
        #expect(choices.first?.label.hasPrefix("1. ") == true)
        // The reply a tap sends reads back as the same pick.
        for (i, c) in choices.enumerated() {
            let words = c.reply.split(separator: " ").map(String.init).filter { $0 != "the" }
            #expect(HandsCancelParse.ordinalIndex(words, n: 3) == i)
        }
        let reminders = (0..<2).map { HandsBooking(id: "r\($0)", kind: .reminder, fireAt: n + Double($0 + 1) * 3600, text: "made-up \($0)") }
        let two = HandsTimer.askWhich(reminders, kind: .reminder, clock: Self.clock, lead: "You have 2 reminders")
        #expect(ErrandChoices.read(two.text).count == 2, "\(two.text)")
    }

    @Test func herYesOrNoQuestionBecomesTwoChoices() {
        let n = Self.t0.timeIntervalSince1970
        let timers = (1...2).map { HandsBooking(id: "t\($0)", kind: .timer, fireAt: n + Double($0) * 600, text: "", lasts: Double($0) * 600) }
        let confirm = HandsTimer.confirm(timers, kind: .timer, clock: Self.clock)
        #expect(ErrandChoices.read(confirm.text).map(\.reply) == ["yes", "no"], "\(confirm.text)")
        let r = route(.clear, .init(line: confirm.text, kind: .hands, hands: .asked))
        #expect(r.outcome == .needsYou && r.choices.count == 2)
    }

    @Test func herOwnWordsNeverBecomeChoices() {
        for line in ["Which one should I cancel?", "Do you want tea or coffee?", "Say yes if you like.", "", "Okay."] {
            #expect(ErrandChoices.read(line).isEmpty, "\(line)")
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
