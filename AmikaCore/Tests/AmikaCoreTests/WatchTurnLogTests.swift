import Foundation
import Testing
@testable import AmikaCore

// watch-link step 5: per-turn timing into Amika Lab, numbers only. The clock is a plain number (R-024).
@Suite("Watch turn log: time to first sound and answered, per turn")
struct WatchTurnLogTests {
    let t0: TimeInterval = 1_000_000

    @Test func eachTurnHasItsTimeToFirstSound() {
        var log = WatchTurnLog()
        log.started("a", at: t0)
        let r1 = log.sounded("a", at: t0 + 1.84)
        #expect(r1)
        log.started("b", at: t0 + 10)
        let r2 = log.sounded("b", at: t0 + 12.5)
        #expect(r2)
        #expect(log.turns == [WatchTurnRecord(turn: 1, firstSoundMs: 1_840, answered: true),
                              WatchTurnRecord(turn: 2, firstSoundMs: 2_500, answered: true)])
        #expect(log.lines == ["Turn 2: 2500 ms", "Turn 1: 1840 ms"])
    }

    @Test func aFailedTurnIsNotAnsweredAndATextOnlyOneIs() {
        var log = WatchTurnLog()
        log.started("a", at: t0)
        let r3 = log.unanswered("a")
        #expect(r3)
        log.started("b", at: t0 + 5)
        let r4 = log.answeredSilently("b")
        #expect(r4)
        #expect(log.lines == ["Turn 2: answered, no sound", "Turn 1: not answered"])
    }

    @Test func aTurnClosesOnceWhateverComesAfter() {
        var log = WatchTurnLog()
        log.started("a", at: t0)
        log.started("a", at: t0 + 3)  // a second "recording ended" for the same turn changes nothing
        let r5 = log.sounded("a", at: t0 + 2)
        #expect(r5)
        // A duplicated last chunk, the reply ending, a late failure: the turn is already closed (R-022: never doubled).
        let r6 = log.sounded("a", at: t0 + 4)
        #expect(!r6)
        let r7 = log.answeredSilently("a")
        #expect(!r7)
        let r8 = log.unanswered("a")
        #expect(!r8)
        log.started("a", at: t0 + 9)  // a repeat of a closed turn's id does not open a new turn
        #expect(log.turns == [WatchTurnRecord(turn: 1, firstSoundMs: 2_000, answered: true)])
    }

    @Test func aTurnWithNoAnswerRunsOutOfTime() {
        var log = WatchTurnLog()
        log.started("a", at: t0)
        log.started("b", at: t0 + 60)
        let r9 = log.expire(now: t0 + WatchTurnLog.unansweredAfter - 1)
        #expect(!r9)
        let r10 = log.expire(now: t0 + WatchTurnLog.unansweredAfter)
        #expect(r10)
        #expect(log.turns == [WatchTurnRecord(turn: 1, firstSoundMs: nil, answered: false)])
        let late = log.sounded("a", at: t0 + 200)  // an answer after it was given up on does not reopen it
        #expect(!late)
        let r11 = log.sounded("b", at: t0 + 63)
        #expect(r11)
        #expect(log.lines == ["Turn 2: 3000 ms", "Turn 1: not answered"])
    }

    @Test func nothingHeardIsNoTurn() {
        var log = WatchTurnLog()
        log.started("a", at: t0)
        log.withdrawn("a")
        let r12 = log.unanswered("a")
        #expect(!r12)
        let r13 = log.expire(now: t0 + 1_000)
        #expect(!r13)
        #expect(log.turns.isEmpty)
        #expect(log.results(at: t0).allSatisfy { $0.status == .notMeasured })
    }

    @Test func theLabGetsNumbersOnly() throws {
        var log = WatchTurnLog()
        for (i, ms) in [1_200.0, 1_800, 2_400].enumerated() {
            log.started("turn-\(i)", at: t0 + Double(i) * 30)
            log.sounded("turn-\(i)", at: t0 + Double(i) * 30 + ms / 1_000)
        }
        log.started("turn-gone", at: t0 + 200)
        log.unanswered("turn-gone")
        let results = log.results(at: t0 + 300)
        let sound = try #require(results.first { $0.check == .talkFirstSound })
        #expect(sound.samples == 3 && sound.lost == 1 && sound.status == .info && sound.unit == .ms)
        #expect(abs((sound.meanMs ?? 0) - 1_800) < 0.001)
        let answered = try #require(results.first { $0.check == .talkAnswered })
        #expect(answered.samples == 4 && answered.value == 3 && answered.lost == 1 && answered.status == .fail)
        #expect(answered.unit == .count)
        // Nothing in a result or a line names a turn's id or words.
        let json = String(decoding: try JSONEncoder().encode(results), as: UTF8.self)
        #expect(!json.contains("turn-"))
        #expect(log.lines.allSatisfy { !$0.contains("turn-") })
    }

    @Test func allTurnsLostFailsRatherThanReadingNotMeasured() {
        var log = WatchTurnLog()
        log.started("a", at: t0)
        log.unanswered("a")
        let sound = log.results(at: t0).first { $0.check == .talkFirstSound }
        #expect(sound?.status == .fail)
    }

    @Test func theLogKeepsTheRecentTurnsOnly() {
        var log = WatchTurnLog()
        for i in 0..<(WatchTurnLog.capacity + 7) {
            log.started("t\(i)", at: t0 + Double(i))
            log.sounded("t\(i)", at: t0 + Double(i) + 1)
        }
        #expect(log.turns.count == WatchTurnLog.capacity)
        #expect(log.turns.first?.turn == 8)
        #expect(log.turns.last?.turn == WatchTurnLog.capacity + 7)
    }

    @Test func theWatchLogsEveryTurnArmedOrNot() throws {
        let lab = try ResilienceAuditTests.source("AmikaWatch/Views/LabView.swift")
        let recordEnded = try ResilienceAuditTests.body(of: "func talkRecordEnded(", in: lab)
        let started = try #require(recordEnded.range(of: "turnLog.started("))
        let armed = try #require(recordEnded.range(of: "guard talkArmed"))
        #expect(started.lowerBound < armed.lowerBound)
        let playback = try ResilienceAuditTests.body(of: "func talkPlaybackStarted(", in: lab)
        let sounded = try #require(playback.range(of: "turnLog.sounded("))
        #expect(sounded.lowerBound < (playback.range(of: "guard talkArmed")?.lowerBound ?? playback.endIndex))
        #expect(lab.contains("log.expire(now: now)"))
        let model = try ResilienceAuditTests.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let after = try ResilienceAuditTests.body(of: "private func afterTalkEvent(", in: model)
        for hook in ["lab.talkWithdrawn(talkId)", "lab.talkUnanswered(talkId)", "lab.talkAnsweredSilently(talkId)"] {
            #expect(after.contains(hook), "\(hook)")
        }
    }

    @Test func theTwoChecksAreWatchChecks() {
        #expect(LabCheck.talkFirstSound.rawValue == "talk_first_sound" && LabCheck.talkFirstSound.device == .watch)
        #expect(LabCheck.talkAnswered.rawValue == "talk_answered" && LabCheck.talkAnswered.device == .watch)
        #expect(LabCheck.talkFirstSound.failsWhenAllLost)
    }
}
