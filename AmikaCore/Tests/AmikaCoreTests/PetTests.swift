import Foundation
import Testing
@testable import AmikaCore

@Suite("Amika Pet (V15_DESIGN section 8)")
struct PetStateTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func derive(talk: PetTalkPhase = .none, jobs: PetJobs = PetJobs(), approvals: Int = 0, quiet: Bool = false,
                outcome: PetOutcome? = nil) -> PetState {
        PetState.derive(talk: talk, jobs: jobs, approvals: approvals, quietHours: quiet, lastOutcome: outcome, now: now)
    }

    @Test func precedenceFollowsTheContract() {
        let happy = PetOutcome(success: true, at: now)
        // Each rung beats everything below it.
        #expect(derive(talk: .talking, jobs: PetJobs(running: 2), approvals: 1, quiet: true, outcome: happy) == .waitingForYou)
        #expect(derive(talk: .talking, jobs: PetJobs(running: 2, needsYou: 1)) == .waitingForYou)
        #expect(derive(talk: .talking, jobs: PetJobs(running: 2), quiet: true, outcome: happy) == .talking)
        #expect(derive(talk: .listening, jobs: PetJobs(running: 2), quiet: true, outcome: happy) == .listening)
        #expect(derive(talk: .thinking, jobs: PetJobs(running: 2), quiet: true, outcome: happy) == .thinking)
        #expect(derive(jobs: PetJobs(running: 1), quiet: true, outcome: happy) == .working)
        #expect(derive(quiet: true, outcome: happy) == .happy)
        #expect(derive(quiet: true, outcome: PetOutcome(success: false, at: now)) == .sad)
        #expect(derive(quiet: true) == .sleeping)
        #expect(derive() == .idle)
    }

    @Test func wakeWordGlowSitsBetweenOutcomeAndSleep() {
        func armed(talk: PetTalkPhase = .none, jobs: PetJobs = PetJobs(), quiet: Bool = false, outcome: PetOutcome? = nil) -> PetState {
            PetState.derive(talk: talk, jobs: jobs, approvals: 0, quietHours: quiet, lastOutcome: outcome, now: now, wakeWordArmed: true)
        }
        #expect(armed() == .listeningForWakeWord)
        #expect(armed(quiet: true) == .listeningForWakeWord)  // mic armed: never drawn asleep
        #expect(armed(outcome: PetOutcome(success: true, at: now)) == .happy)
        #expect(armed(jobs: PetJobs(running: 1)) == .working)
        #expect(armed(talk: .listening) == .listening)
        #expect(PetLook.of(.listeningForWakeWord).extra == .softGlow && PetLook.of(.listening).extra == .earGlow)
        #expect(PetState.derive(talk: TalkState.idle, quietHours: false, lastOutcome: nil, now: now, wakeWordArmed: true) == .listeningForWakeWord)
    }

    @Test func pngSeamFallsBackToTheDrawing() {
        #expect(PetState.idle.pngAsset == "amika_idle" && PetState.waitingForYou.pngAsset == "amika_alert")
        #expect(PetState.listeningForWakeWord.pngAsset == "amika_listening")
        #expect(PetState.sleeping.pngAsset == nil && PetState.working.pngAsset == nil && PetState.sad.pngAsset == nil)
        let names = Set(PetState.allCases.compactMap(\.pngAsset))
        #expect(names == ["amika_idle", "amika_listening", "amika_thinking", "amika_talking", "amika_happy", "amika_alert"])
        #expect(PetState.talking.pngFrame(elapsed: 0.1, reduceMotion: false) == "amika_talking")
        // Blink: idle frames swap to amika_blink for 120 ms every 4 s; never under Reduce Motion.
        #expect(PetState.idle.pngFrame(elapsed: 0.05, reduceMotion: false) == "amika_blink")
        #expect(PetState.idle.pngFrame(elapsed: 8.1, reduceMotion: false) == "amika_blink")
        #expect(PetState.idle.pngFrame(elapsed: 0.13, reduceMotion: false) == "amika_idle")
        #expect(PetState.idle.pngFrame(elapsed: 2, reduceMotion: false) == "amika_idle")
        #expect(PetState.idle.pngFrame(elapsed: 0.05, reduceMotion: true) == "amika_idle")
        #expect(PetState.happy.pngFrame(elapsed: 0.05, reduceMotion: false) == "amika_happy")
        #expect(PetState.talking.pngFrame(elapsed: 4.5, reduceMotion: false) == "amika_idle")  // flap idle half, past the blink
        #expect(PetState.talking.pngFrame(elapsed: 4.0, reduceMotion: false) == "amika_blink")  // flap idle half, blinking
        #expect(PetState.talking.pngFrame(elapsed: 0.05, reduceMotion: false) == "amika_talking")
        #expect(PetState.talking.pngFrame(elapsed: 0.4, reduceMotion: false) == "amika_idle")
        #expect(PetState.talking.pngFrame(elapsed: 0.4, reduceMotion: true) == "amika_talking")
        // One mapping: the PNG names are the lead's AvatarState.assetName.
        #expect(PetState.allCases.allSatisfy { $0.pngAsset == $0.pngAvatar?.assetName })
        #expect(PetState.sleeping.pngFrame(elapsed: 0.4, reduceMotion: false) == nil)
    }

    @Test func outcomeLastsTenSeconds() {
        let at = now.addingTimeInterval(-9.9)
        #expect(derive(outcome: PetOutcome(success: true, at: at)) == .happy)
        #expect(derive(outcome: PetOutcome(success: true, at: now.addingTimeInterval(-10))) == .idle)
        #expect(derive(outcome: PetOutcome(success: false, at: now.addingTimeInterval(-60))) == .idle)
        // A clock that jumped back does not keep her happy forever.
        #expect(derive(outcome: PetOutcome(success: true, at: now.addingTimeInterval(30))) == .idle)
        #expect(PetState.outcomeWindow == 10)
    }

    @Test func replyMoodFromTheBridgesAvatarState() {
        // M4: the Bridge maps OpenAmika's emotion to avatar_state; the pet reads that, it has no mapping of its own.
        #expect(PetOutcome.after(reply: AvatarState(bridge: "happy"), at: now) == PetOutcome(success: true, at: now))
        #expect(PetOutcome.after(reply: AvatarState(bridge: "sad"), at: now) == PetOutcome(success: false, at: now))
        #expect(PetOutcome.after(reply: .talking, at: now) == nil && PetOutcome.after(reply: .alert, at: now) == nil)
    }

    @Test func pausedOrStoppedTurnsHaveNoMood() {
        // Review 8: a paused turn counted as a success.
        #expect(PetOutcome.after(previous: .talking, now: .paused(reason: "Quiet hours"), at: now) == nil)
    }

    @Test func phoneTurnEndsOnCancelAndIgnoresAnOldTimer() {
        // Review B3: talkInterrupted / reassembly timeout left the iPhone on listening, keeping the Live Activity open.
        var turn = PetPhoneTurn()
        turn.audioArrived()
        #expect(turn.phase == .listening)
        turn.cancelled()
        #expect(turn.phase == .none)
        #expect(PetActivityPlan.next(active: PetActivityContent(state: .listening, jobs: PetJobs(), approvals: 0), talk: turn.phase,
                                     jobs: PetJobs(), approvals: 0, quietHours: false, lastOutcome: nil, now: now)
                == .end(PetActivityContent(state: .idle, jobs: PetJobs(), approvals: 0)))
        // Review 7: barge-in while she speaks; the first reply's timer must not end the new turn.
        turn.audioArrived()
        turn.waitingOnBridge()
        let first = turn.replied(mood: .happy)
        turn.audioArrived()
        #expect(turn.finish(token: first, at: now) == (false, nil) && turn.phase == .listening)
        turn.waitingOnBridge()
        let second = turn.replied(mood: .sad)
        let end = turn.finish(token: second, at: now)
        #expect(end.ended && end.outcome == PetOutcome(success: false, at: now) && turn.phase == .none)
        // A cancel during the reply also voids its timer.
        turn.audioArrived()
        let third = turn.replied(mood: .happy)
        turn.cancelled()
        #expect(!turn.finish(token: third, at: now).ended)
    }

    @Test func turnOutcomes() {
        #expect(PetOutcome.after(previous: .talking, now: .idle, at: now) == PetOutcome(success: true, at: now))
        #expect(PetOutcome.after(previous: .thinking, now: .failed(.tooSlow), at: now) == PetOutcome(success: false, at: now))
        #expect(PetOutcome.after(previous: .talking, now: .replayOffered(text: "x"), at: now) == PetOutcome(success: false, at: now))
        #expect(PetOutcome.after(previous: .listening, now: .idle, at: now) == nil)  // the user stopped: no outcome
        #expect(PetOutcome.after(previous: .none, now: .failed(.micDenied), at: now) == nil)  // already shown once
        #expect(PetOutcome.after(previous: .talking, now: .speaking(text: "", fallback: false), at: now) == nil)
    }

    @Test func talkStateMapsOntoPhases() {
        #expect(PetTalkPhase(TalkState.listening(startedAt: 0)) == .listening)
        #expect(PetTalkPhase(TalkState.thinking(since: 0, slow: true)) == .thinking)
        #expect(PetTalkPhase(TalkState.speaking(text: "hi", fallback: false)) == .talking)
        for idle in [TalkState.idle, .replayOffered(text: "x"), .failed(.didNotHear), .paused(reason: "call")] {
            #expect(PetTalkPhase(idle) == PetTalkPhase.none)
        }
        #expect(PetState.derive(talk: TalkState.speaking(text: "", fallback: true), quietHours: true, lastOutcome: nil, now: now) == .talking)
    }

    @Test func quietHoursMakeHerSleepWithTheRealClock() {
        let cal = newYork()
        let quiet = QuietHours()  // 23:00-07:00
        let night = at(2026, 12, 1, 23, 30)
        let state = PetState.derive(talk: TalkState.idle, quietHours: quiet.contains(night, calendar: cal), lastOutcome: nil, now: night)
        #expect(state == .sleeping)
        let day = at(2026, 12, 1, 9)
        #expect(PetState.derive(talk: TalkState.idle, quietHours: quiet.contains(day, calendar: cal), lastOutcome: nil, now: day) == .idle)
    }

    @Test func negativeJobCountsAreClamped() {
        #expect(PetJobs(running: -3, needsYou: -1) == PetJobs())
        #expect(derive(jobs: PetJobs(running: -1)) == .idle)
    }

    @Test func avatarStatesFromTheBridgeMap() {
        #expect(PetState(avatar: .alert) == .waitingForYou && PetState(avatar: .surprised) == .waitingForYou)
        #expect(PetState(avatar: .talking) == .talking && PetState(avatar: .sad) == .sad && PetState(avatar: .idle) == .idle)
    }

    @Test func everyStateHasItsOwnLookAndWords() {
        let looks = PetState.allCases.map(PetLook.of)
        // A distinct look per state (brief must 1): no two states draw the same face.
        for (i, a) in looks.enumerated() {
            for b in looks[(i + 1)...] {
                #expect(a != b)
            }
        }
        #expect(Set(PetState.allCases.map(\.spokenLabel)).count == PetState.allCases.count)
        #expect(PetLook.of(.sleeping).eyes == .closed && PetLook.of(.sleeping).extra == .zzz)
        #expect(PetLook.of(.working).extra == .gear && PetLook.of(.waitingForYou).extra == .raisedHand)
        #expect(PetLook.of(.happy).extra == .sparkle && PetLook.of(.sad).mouth == .frown)
        #expect(PetLook.of(.listening).extra == .earGlow && PetLook.of(.thinking).eyes == .lookUp)
        #expect(PetLook.of(.talking).mouth == .open && PetPalette.pink == "#FF6FAE")
        #expect(PetPalette.iris == "#5DB8EC" && PetPalette.ribbon == "#A9DCF5")  // blue eyes, light-blue ribbons
    }

    @Test func stateNamesAreStableForTheWidgetsAndScreenshots() {
        #expect(PetState.allCases.map(\.rawValue) == ["idle", "listening", "thinking", "talking", "working", "waitingForYou",
                                                     "happy", "sad", "sleeping", "listeningForWakeWord"])
    }
}

@Suite("Amika Pet motion (spec 19.1)")
struct PetMotionTests {
    @Test func reduceMotionAndSleepAreStill() {
        for state in PetState.allCases {
            for t in stride(from: 0.0, to: 8, by: 0.05) {
                let frame = PetFrame.at(t, state: state, reduceMotion: true)
                #expect(frame.scale == 1 && frame.bounce == 0 && !frame.blinking && frame.gearAngle == 0)
                #expect(frame == PetFrame.at(0, state: state, reduceMotion: true))
            }
        }
        for t in stride(from: 0.0, to: 8, by: 0.05) {
            #expect(PetFrame.at(t, state: .sleeping, reduceMotion: false) == PetFrame.at(0, state: .sleeping, reduceMotion: false))
        }
        // Talking under Reduce Motion: mouth shown half open, not flapping.
        #expect(PetFrame.at(0.4, state: .talking, reduceMotion: true).mouthOpen == 0.6)
    }

    @Test func breathesBetweenOneAndOnePointZeroThreeOverTwoSeconds() {
        let scales = stride(from: 0.0, to: 2, by: 0.01).map { PetFrame.at($0, state: .idle, reduceMotion: false).scale }
        #expect(abs(scales.min()! - 1) < 0.0001)
        #expect(abs(scales.max()! - 1.03) < 0.0001)
        #expect(abs(PetFrame.at(1, state: .idle, reduceMotion: false).scale - 1.03) < 0.0001)
        #expect(abs(PetFrame.at(0.3, state: .idle, reduceMotion: false).scale - PetFrame.at(2.3, state: .idle, reduceMotion: false).scale) < 0.0001)
    }

    @Test func blinksForATenthEveryFourSeconds() {
        #expect(PetFrame.at(0.05, state: .idle, reduceMotion: false).blinking)
        #expect(!PetFrame.at(0.15, state: .idle, reduceMotion: false).blinking)
        #expect(PetFrame.at(4.05, state: .idle, reduceMotion: false).blinking)
        #expect(!PetFrame.at(2, state: .idle, reduceMotion: false).blinking)
        #expect(!PetFrame.at(0.05, state: .happy, reduceMotion: false).blinking)  // eyes already closed arcs
    }

    @Test func talkingFlapsEveryThreeTenths() {
        #expect(PetFrame.at(0.1, state: .talking, reduceMotion: false).mouthOpen == 1)
        #expect(PetFrame.at(0.4, state: .talking, reduceMotion: false).mouthOpen == 0.2)
        #expect(PetFrame.at(0.7, state: .talking, reduceMotion: false).mouthOpen == 1)
        #expect(PetFrame.at(0.4, state: .idle, reduceMotion: false).mouthOpen == 0)
    }

    @Test func onlyBusyStatesMove() {
        #expect(PetFrame.at(1.3, state: .working, reduceMotion: false).gearAngle > 0)
        #expect(PetFrame.at(1.3, state: .idle, reduceMotion: false).gearAngle == 0)
        #expect(PetFrame.at(0.5, state: .waitingForYou, reduceMotion: false).bounce < 0)
        #expect(PetFrame.at(0.25, state: .happy, reduceMotion: false).bounce < 0)
        #expect(PetFrame.at(0.5, state: .thinking, reduceMotion: false).bounce == 0)
        #expect(Set(stride(from: 0.0, to: 1.2, by: 0.1).map { PetFrame.at($0, state: .thinking, reduceMotion: false).step }) == [0, 1, 2])
    }
}

@Suite("Complication data (spec 4.3, 17.7)")
struct PetComplicationTests {
    let digest = DigestPush(id: "p", digestId: "d", timestamp: 0, needsReplyCount: 4, waitingCount: 1, items: [
        DigestItem(id: "1", senderName: "Sarah Lee", senderEmail: "sarah@example.com", subject: "SECRET-SUBJECT",
                   snippet: "SECRET-SNIPPET", urgency: .needsReply, urgencyReason: "SECRET-REASON",
                   suggestedReply: "SECRET-REPLY", receivedAt: "", source: .gmail),
        DigestItem(id: "2", senderName: "mike@example.com", senderEmail: "mike@example.com", subject: "s", snippet: "s",
                   urgency: .needsReply, urgencyReason: "", receivedAt: "", source: .outlook),
        DigestItem(id: "3", senderName: "Ana Ruiz", senderEmail: "a@x", subject: "s", snippet: "s", urgency: .waiting,
                   urgencyReason: "", receivedAt: "", source: .gmail),
        DigestItem(id: "4", senderName: "  Bo\u{7} Chen ", senderEmail: "b@x", subject: "s", snippet: "s", urgency: .needsReply,
                   urgencyReason: "", receivedAt: "", source: .gmail),
        DigestItem(id: "5", senderName: "Dee Kay", senderEmail: "d@x", subject: "s", snippet: "s", urgency: .needsReply,
                   urgencyReason: "", receivedAt: "", source: .gmail),
    ], summary: "SECRET-SUMMARY", moreCount: 0)

    func snapshot(_ state: PetState = .idle, needs: Int? = nil, approvals: Int = 0, receivedAt: Date = .now) -> PetSnapshot {
        let d = needs.map { ComplicationDigest(digestId: "d\($0)", needsReplyCount: $0, names: $0 > 0 ? ["Sarah Lee"] : [],
                                               receivedAt: receivedAt) }
        return PetSnapshot(state: state, digest: d, approvals: approvals, updatedAt: receivedAt)
    }

    @Test func snapshotHoldsCountsAndFirstNamesOnly() throws {
        let snap = PetSnapshot(state: .waitingForYou, digest: ComplicationDigest(push: digest, receivedAt: Date(timeIntervalSince1970: 5)),
                               approvals: 1, updatedAt: Date(timeIntervalSince1970: 5))
        #expect(snap.names == ["Sarah", "mike"])  // the lead's ComplicationDigest: NEEDS_REPLY only, at most two
        #expect(snap.needsReply == 4 && snap.approvals == 1)
        let json = String(decoding: snap.encoded(), as: UTF8.self)
        for secret in ["SECRET", "example.com", "Lee", "Ruiz", "@"] {
            #expect(!json.contains(secret), "complication data leaks \(secret)")
        }
        #expect(PetSnapshot.decode(snap.encoded()) == snap)
        #expect(PetSnapshot.decode(Data("junk".utf8)) == nil && PetSnapshot.decode(nil) == nil)
    }

    @Test func familyTextsComeFromTheLeadsEntry() {
        let cal = newYork()
        let now = at(2026, 12, 1, 14, 5, cal)
        let entry = PetComplication.timeline(snapshot(needs: 4, receivedAt: now), now: now, quietHours: QuietHours(),
                                             calendar: cal, clock: .twelve).entries[0]
        #expect(entry.circularText == "4" && entry.inlineText == "Amika • 4 need reply" && entry.showsDot)
        #expect(entry.spokenSummary == "Amika, 4 need reply, from Sarah")
        let calm = PetComplication.timeline(snapshot(needs: 0, approvals: 2, receivedAt: now), now: now,
                                            quietHours: QuietHours(), calendar: cal, clock: .twelve).entries[0]
        #expect(calm.inlineText == "Amika • 2 to approve" && calm.showsDot)
        let none = PetComplication.timeline(nil, now: now, quietHours: QuietHours(), calendar: cal, clock: .twelve).entries[0]
        #expect(!none.hasData && none.inlineText == "Amika" && none.spokenSummary == "Amika, no digest yet")
    }

    @Test func placeholderIsNeverEmpty() {
        let p = PetComplication.placeholder(now: .now, calendar: newYork(), clock: .twelve)
        #expect(p.needsReply == 2 && p.names == ["Sarah", "Mike"] && p.state == .waitingForYou && p.entry.isSample)
    }

    @Test func timelineFollowsTheLeadsDatesWithQuietHoursSleeping() {
        let cal = newYork()
        let now = at(2026, 12, 1, 20, 17, cal)
        let snap = snapshot(.talking, needs: 0, receivedAt: now)
        let built = PetComplication.timeline(snap, now: now, quietHours: QuietHours(), calendar: cal, clock: .twelve)
        let lead = ComplicationTimeline.build(now: now, digest: snap.digest, calendar: cal, clock: .twelve)
        #expect(built.entries.map(\.entry) == lead.entries && built.reloadAfter == lead.reloadAfter)
        #expect(built.entries[0].state == .idle && built.entries[0].hourLabel == "8pm")  // talking is not kept for the hour
        for e in built.entries.dropFirst() {
            let hour = cal.component(.hour, from: e.date)
            #expect(e.state == ((hour >= 23 || hour < 7) ? .sleeping : .idle), "at \(hour)")
        }
    }

    @Test func timelineKeepsWhatNeedsHer() {
        let cal = newYork()
        let now = at(2026, 12, 1, 10, 0, cal)
        let entries = PetComplication.timeline(snapshot(needs: 2, receivedAt: now), now: now, quietHours: QuietHours(enabled: false),
                                               calendar: cal, clock: .twentyFour).entries
        #expect(entries.dropFirst().allSatisfy { $0.state == .waitingForYou })
        let approvals = PetComplication.timeline(snapshot(needs: 0, approvals: 1, receivedAt: now), now: now,
                                                 quietHours: QuietHours(), calendar: cal, clock: .twelve).entries
        #expect(approvals.dropFirst().allSatisfy { $0.state == .waitingForYou })
        // Now, in quiet hours, an idle pet is drawn asleep.
        let night = at(2026, 12, 1, 2, 0, cal)
        #expect(PetComplication.timeline(snapshot(needs: 0, receivedAt: night), now: night, quietHours: QuietHours(),
                                         calendar: cal, clock: .twelve).entries[0].state == .sleeping)
    }

    @Test func aTalkTurnDoesNotSpendTheReloadBudget() {
        // Review B2: listening, thinking, talking, happy each spent one of the 4 reloads, so the next digest was refused.
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var guardian = ComplicationReloadGuard()
        func reload(_ state: PetState, needs: Int, _ dt: TimeInterval) -> Bool {
            let snap = snapshot(state, needs: needs, receivedAt: t0)
            return guardian.shouldReload(digestId: snap.reloadKey, timeZone: .gmt, clock: .twelve, now: t0.addingTimeInterval(dt))
        }
        #expect(reload(.idle, needs: 1, 0))
        for (i, state) in [PetState.listening, .thinking, .talking, .happy, .sad, .idle].enumerated() {
            #expect(!reload(state, needs: 1, Double(i + 1)), "\(state) spent a reload")
        }
        #expect(reload(.idle, needs: 3, 600))   // the next digest still gets through
        #expect(reload(.waitingForYou, needs: 3, 700))  // and a lasting change does too
        // Entry 0 never holds a short-lived state for the hour.
        #expect(snapshot(.talking, needs: 0).state == .idle && snapshot(.working, needs: 0).state == .working)
    }

    @Test func reloadKeyIgnoresUpdatedAt() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var a = snapshot(needs: 1, receivedAt: t0)
        let key = a.reloadKey
        a.updatedAt = t0.addingTimeInterval(60)
        #expect(a.reloadKey == key)
        a.state = .waitingForYou
        #expect(a.reloadKey != key)
        var guardian = ComplicationReloadGuard()
        func reload(_ s: PetSnapshot, _ dt: TimeInterval) -> Bool {
            guardian.shouldReload(digestId: s.reloadKey, timeZone: .gmt, clock: .twelve, now: t0.addingTimeInterval(dt))
        }
        #expect(reload(a, 0) && !reload(a, 5))
    }
}

@Suite("iPhone Live Activity plan (steal list #19)")
struct PetActivityTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func startsDuringTalkAndJobsAndEndsAfterTheOutcome() {
        let start = PetActivityPlan.next(active: nil, talk: .listening, jobs: PetJobs(), approvals: 0, quietHours: false,
                                         lastOutcome: nil, now: now)
        guard case .start(let content) = start else { Issue.record("expected start, got \(start)"); return }
        #expect(content.state == .listening && content.line == "Listening...")
        #expect(PetActivityPlan.next(active: content, talk: .listening, jobs: PetJobs(), approvals: 0, quietHours: false,
                                     lastOutcome: nil, now: now) == .nothing)
        let speaking = PetActivityPlan.next(active: content, talk: .talking, jobs: PetJobs(), approvals: 0, quietHours: false,
                                            lastOutcome: nil, now: now)
        #expect(speaking == .update(PetActivityContent(state: .talking, jobs: PetJobs(), approvals: 0)))
        let done = PetOutcome(success: true, at: now)
        let happy = PetActivityPlan.next(active: content, talk: .none, jobs: PetJobs(), approvals: 0, quietHours: false,
                                         lastOutcome: done, now: now.addingTimeInterval(2))
        #expect(happy == .update(PetActivityContent(state: .happy, jobs: PetJobs(), approvals: 0)))
        let later = PetActivityPlan.next(active: PetActivityContent(state: .happy, jobs: PetJobs(), approvals: 0), talk: .none,
                                         jobs: PetJobs(), approvals: 0, quietHours: false, lastOutcome: done, now: now.addingTimeInterval(11))
        #expect(later == .end(PetActivityContent(state: .idle, jobs: PetJobs(), approvals: 0)))
        #expect(PetActivityPlan.next(active: nil, talk: .none, jobs: PetJobs(), approvals: 3, quietHours: false,
                                     lastOutcome: nil, now: now) == .nothing)  // approvals alone: widgets, not an activity
    }

    @Test func jobsKeepItRunningWithCounts() {
        let plan = PetActivityPlan.next(active: nil, talk: .none, jobs: PetJobs(running: 2), approvals: 0, quietHours: true,
                                        lastOutcome: nil, now: now)
        #expect(plan == .start(PetActivityContent(state: .working, jobs: PetJobs(running: 2), approvals: 0)))
        #expect(PetActivityContent(state: .working, jobs: PetJobs(running: 1), approvals: 0).line == "1 job running")
        let waiting = PetActivityContent(state: .waitingForYou, jobs: PetJobs(running: 1, needsYou: 1), approvals: 1)
        #expect(waiting.line == "2 need you" && waiting.needsYou == 2)
        #expect(PetActivityContent(state: .waitingForYou, jobs: PetJobs(needsYou: 1), approvals: 0).line == "1 needs you")
    }
}
