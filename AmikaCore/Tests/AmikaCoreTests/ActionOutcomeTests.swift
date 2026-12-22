import Foundation
import Testing
@testable import AmikaCore

@Suite("watch-link step 3: every action ends in done, pending, not sent or unknown, and her words match")
struct ActionOutcomeTests {
    @Test func theFourLines() {
        #expect(ActionOutcome.done.line() == "I've set it")
        #expect(ActionOutcome.pending.line(waitingOn: "your yes") == "It's waiting on your yes")
        #expect(ActionOutcome.notSent.line() == "I couldn't send it")
        #expect(ActionOutcome.unknown.line() == "I'm not sure it went through")
        for outcome in ActionOutcome.allCases {
            #expect(HonestWords.fits(outcome.line(), outcome))
            #expect(HonestWords.claimsDone(outcome.line()) == (outcome == .done), "\(outcome)")
        }
    }

    @Test func doneIsNeverSaidForUnknown() {
        for line in ["Done", "I've set it", "Sent", "It's done.", "The light is set.", "I've sent it."] {
            #expect(HonestWords.claimsDone(line), "\(line)")
            #expect(!HonestWords.fits(line, .unknown) && !HonestWords.fits(line, .notSent), "\(line)")
        }
        for line in ["I'm not sure it went through", "I couldn't send it", "Not sent - Open iPhone app to reconnect",
                     "I asked Home to lock it, but it didn't read back as locked, so I can't say it's done."] {
            #expect(!HonestWords.claimsDone(line), "\(line)")
        }
    }

    // MARK: her hands and reminders

    @Test func handsOutcomes() {
        #expect(ActionOutcome.of(HandsOutcome.acted) == .done)
        #expect(ActionOutcome.of(HandsOutcome.asked) == .pending)
        #expect(ActionOutcome.of(HandsOutcome.refused) == .notSent)
        #expect(ActionOutcome.of(HandsOutcome.nothing) == nil)  // nothing to report
    }

    @Test func remindersAndTimersAsIOSAnswered() {
        #expect(ActionOutcome.of(HandsBookResult.booked) == .done)
        for r in [HandsBookResult.notAllowed, .refused, .unconfirmed] { #expect(ActionOutcome.of(r) == .notSent) }
        let refusals = [HandsLine.notAllowed, HandsLine.alarmNotAllowed, HandsLine.notBooked, HandsLine.notConfirmed]
        for line in refusals { #expect(HonestWords.fits(line, .notSent) && !HonestWords.claimsDone(line), "\(line)") }
    }

    // MARK: errands

    @Test func errandOutcomes() {
        #expect(ActionOutcome.of(HandsErrandResult.answered("It's 12 degrees.", from: HandsErrandResult.openMeteo)) == .done)
        let failed = HandsErrandResult.failed(HandsFacts.unavailable)
        #expect(ActionOutcome.of(failed) == .notSent && HonestWords.fits(failed.line, .notSent))
        for line in [HandsPlaces.locationDenied, HandsLists.unavailable, HandsMusic.unavailable] {
            #expect(!HonestWords.claimsDone(line), "\(line)")
        }
    }

    // MARK: home

    @Test func homeWrites() {
        #expect(ActionOutcome.of(HomeWriteStatus.verified) == .done)
        #expect(ActionOutcome.of(HomeWriteStatus.writeFailed) == .notSent)
        #expect(ActionOutcome.of(HomeWriteStatus.writeUnconfirmed) == .unknown)
    }

    @Test func homeTurns() {
        let unconfirmed = HomeWriteReport(deviceId: "k1", value: .power(false), status: .writeUnconfirmed, timedOut: true)
        let failed = HomeWriteReport(deviceId: "k1", value: .power(false), status: .writeFailed)
        #expect(ActionOutcome.of(HomeTurnResult(line: "", outcome: .failed, reports: [failed, unconfirmed])) == .unknown)
        #expect(ActionOutcome.of(HomeTurnResult(line: "", outcome: .failed, reports: [failed])) == .notSent)
        #expect(ActionOutcome.of(HomeTurnResult(line: "", outcome: .verified)) == .done)
        #expect(ActionOutcome.of(HomeTurnResult(line: "", outcome: .asked)) == .pending)
        #expect(ActionOutcome.of(HomeTurnResult(line: "", outcome: .refused)) == .notSent)
        #expect(ActionOutcome.of(HomeTurnResult(line: "", outcome: .nothing)) == nil)
        let unsure = "I'm not sure it went through: Home didn't answer in time when I asked it to turn off the Kitchen Light. It reads on."
        #expect(HonestWords.fits(unsure, .unknown))
        #expect(HonestWords.fits(HomeHands.Lines.unavailable, .notSent))
    }

    // MARK: messages and the link

    @Test func messagesSentForTheWatch() {
        #expect(ActionOutcome.of(ReplyResult(id: "r", timestamp: 1, threadId: "t", success: true, error: "")) == .done)
        #expect(ActionOutcome.of(ReplyResult(id: "r", timestamp: 1, threadId: "t", success: false, error: "502")) == .notSent)
        #expect(ActionOutcome.of(LinkGiveUp.notSent) == .notSent)
        #expect(ActionOutcome.of(LinkGiveUp.unknown) == .unknown)
        #expect(WatchLinkText.gaveUp(.notSent) == WatchLinkText.notSent)
        #expect(WatchLinkText.gaveUp(.unknown) == "I'm not sure it went through - check iPhone")
        #expect(HonestWords.fits(WatchLinkText.gaveUp(.unknown), .unknown))
        #expect(HonestWords.fits(WatchLinkText.notSent, .notSent))
    }

    // MARK: approvals and job stops: two results, reported apart

    @Test func approvalResultsTwoParts() {
        #expect(TwoPartOutcome.of(ActionResult(ok: true)) == TwoPartOutcome(agreed: .done, saved: .done))
        #expect(TwoPartOutcome.of(ActionResult(ok: false, error: "tool_failed")) == TwoPartOutcome(agreed: .done, saved: .notSent))
        #expect(TwoPartOutcome.of(ActionResult(ok: false, error: "already_decided")) == TwoPartOutcome(agreed: .done, saved: .unknown))
        #expect(TwoPartOutcome.of(ActionResult(ok: false, error: "502")) == TwoPartOutcome(agreed: .notSent, saved: .notSent))
    }

    @Test func theWatchsNotesFitTheirOutcomes() {
        let cases: [(ActionResult, String)] = [
            (ActionResult(ok: true), "Done"),
            (ActionResult(ok: true, result: "Sent to Sam"), "Sent to Sam"),
            (ActionResult(ok: false, error: "tool_failed"), "Approved, but it didn't run - tool_failed"),
            (ActionResult(ok: false, error: "already_decided"), "Already handled"),
            (ActionResult(ok: false, error: "502"), "Didn't go through - 502"),
            (ActionResult(ok: false, error: ApprovalSeal.cardChanged), ApprovalSeal.changedNote),
        ]
        for (result, note) in cases {
            #expect(ActionNote.after(result) == note)
            let outcome = ActionNote.outcome(of: result)
            if outcome != .done { #expect(!HonestWords.claimsDone(note), "\(note)") }
        }
        #expect(ActionNote.gaveUp(.unknown) == ActionNote.unsure)
        #expect(ActionNote.gaveUp(.notSent) == "iPhone not reachable - decision not sent")
        #expect(ActionNote.gaveUp(.notSent, stopping: true) == "iPhone not reachable - not stopped")
        #expect(!HonestWords.claimsDone(ActionNote.gaveUp(.unknown)))
    }
}
