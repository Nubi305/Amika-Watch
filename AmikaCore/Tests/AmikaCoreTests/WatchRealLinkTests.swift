import Foundation
import Testing
@testable import AmikaCore

// watch-real: her reply survives a lowered wrist, a dropped send and a relaunch. The iPhone side is ReplyLedger
// behind PhoneServices.send; the Watch side is ReplyReceiver, TalkMachine and ReplyVoiceQueue as WatchViewModel wires
// them. Made-up words only.

@Suite("watch-real: her reply survives a lowered wrist")
struct ReplyPartsTests {
    @Test func partsRoundTripOnTheWireAndAnOlderChunkHasNone() throws {
        var chunk = TalkReplyChunk(id: "t1", sessionId: "s", textChunk: "Hello.", textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: "happy",
                                   fallback: false, error: "", timestamp: 1)
        let plain = try #require(WCMessage(dictionary: WCMessage.talkReply(chunk).dictionary()))
        #expect(plain == .talkReply(chunk))
        chunk.part = 4
        chunk.lastPart = true
        chunk.wholeText = true
        chunk.voiceDropped = true
        let wire = WCMessage.talkReply(chunk).dictionary()
        #expect(wire["part"] as? Int == 4 && wire["last_part"] as? Bool == true && wire["whole_text"] as? Bool == true)
        #expect(wire["voice_dropped"] as? Bool == true)
        #expect(WCMessage(dictionary: wire) == .talkReply(chunk))
        for link in [ReplyLinkMessage.resume(id: "t1", after: -1, voiceAfter: -1, timestamp: 2),
                     .resume(id: "t1", after: 2, voiceAfter: 5, timestamp: 2),
                     .confirm(id: "t1", through: 6, timestamp: 3), .gone(id: "t1", timestamp: 4)] {
            #expect(WCMessage(dictionary: WCMessage.replyLink(link).dictionary()) == .replyLink(link))
        }
        #expect(WCMessage(dictionary: ["type": "reply_confirm", "id": "t1"]) == nil)
        // An older Watch's resume (no voice_after) means no voice to hold back.
        #expect(WCMessage(dictionary: ["type": "reply_resume", "id": "t1", "after": 1]) == .replyLink(.resume(id: "t1", after: 1, voiceAfter: -1, timestamp: 0)))
    }

    @Test func aResentVoiceChunkKeepsItsNumber() {
        var ledger = ReplyLedger()
        let script = ReplyScript()
        var numbers: [Int] = []
        for chunk in script.parts { numbers.append(ledger.stamp(chunk, at: 0).chunk.part ?? -1) }
        #expect(numbers == Array(0..<script.parts.count))
        let again = ledger.stamp(script.parts[3], at: 1)  // audio index 1, asked for again by chunk_missing
        #expect(again.resend && again.chunk.part == 3)
        #expect(ledger.parts.count == script.parts.count)
    }

    @Test func theIPhoneLetsGoOnlyWhenTheLastPartIsConfirmed() {
        var ledger = ReplyLedger()
        for chunk in ReplyScript().parts { _ = ledger.stamp(chunk, at: 0) }
        ledger.confirm(id: "turn", through: 3)
        #expect(ledger.resend(id: "turn", after: 3, at: 1).count == 3)
        ledger.confirm(id: "other", through: 6)
        #expect(ledger.resend(id: "turn", after: -1, at: 1).count == 7)
        ledger.confirm(id: "turn", through: 6)
        #expect(ledger.confirmed && ledger.resend(id: "turn", after: -1, at: 1) == .gone)
    }

    /// Reviewer 30-3: voice older than 60 s is never resent; the part keeps its place and its text.
    @Test func voiceOlderThanSixtySecondsIsNeverResent() {
        var ledger = ReplyLedger()
        for (i, chunk) in ReplyScript().parts.enumerated() { _ = ledger.stamp(chunk, at: Double(i)) }
        let fresh = ledger.resend(id: "turn", after: -1, at: 52).parts
        #expect(fresh.filter { $0.audioChunk?.isEmpty == false }.count == 3)  // voice 0 (stamped at 1) is 51 s old: not served
        let stale = ledger.resend(id: "turn", after: -1, at: 3_606).parts
        #expect(stale.count == 7 && stale.allSatisfy { $0.audioChunk == nil || ($0.audioChunk!.isEmpty && $0.voiceDropped) })
        #expect(stale.map(\.textChunk).joined() == ReplyScript.wholeText)
        #expect(ledger.voiceBytes == 0)
        // Held back after a relaunch: voice through index 1 was handed to the player already.
        var other = ReplyLedger()
        for chunk in ReplyScript().parts { _ = other.stamp(chunk, at: 0) }
        let held = other.resend(id: "turn", after: -1, voiceAfter: 1, at: 1).parts
        #expect(held.filter { $0.audioChunk?.isEmpty == false }.map(\.audioChunkIndex) == [2, 3])
    }

    /// Reviewer 30-8: the kept voice is bounded.
    @Test func theKeptVoiceIsBounded() {
        var ledger = ReplyLedger()
        let bytes = 6_400
        for i in 0..<2_000 {
            let chunk = TalkReplyChunk(id: "long", sessionId: "s", textChunk: "", textIsFinal: false, audioChunk: Data(count: bytes),
                                       audioChunkIndex: i, audioTotalChunks: -1, audioIsFinal: false, avatarState: "", fallback: false,
                                       error: "", timestamp: 0)
            _ = ledger.stamp(chunk, at: Double(i) * 0.01)
        }
        #expect(ledger.voiceBytes <= ReplyLedger.maxVoiceBytes)
        #expect(ledger.parts.count == 2_000)
    }

    @Test func aNewTurnForgetsTheLastTurnsVoiceOnBothSides() {
        var ledger = ReplyLedger()
        for chunk in ReplyScript().parts.prefix(4) { _ = ledger.stamp(chunk, at: 0) }
        var next = ReplyScript().parts[0]
        next.id = "next"
        _ = ledger.stamp(next, at: 1)
        #expect(ledger.resend(id: "turn", after: -1, at: 1) == .gone)
        #expect(ledger.voiceBytes == 0)
        var receiver = ReplyReceiver()
        receiver.begin("turn")
        receiver.begin("next")
        var old = ReplyScript().parts[1]
        old.part = 1
        #expect(receiver.receive(old, at: 2).otherTurn)
    }

    /// Reviewer 30-1: one failed send while the Watch is awake sends no whole text; the Watch asks for the skipped
    /// number at once and her voice is not cut.
    @Test func oneFailedSendWithTheWatchAwakeNeverSendsTheWholeText() {
        var ledger = ReplyLedger()
        for chunk in ReplyScript().parts.prefix(6) { _ = ledger.stamp(chunk, at: 0) }
        #expect(ledger.dropped(id: "turn", reachable: true) == nil)
        #expect(!ledger.wholeTextSent)
        #expect(ledger.dropped(id: "turn", reachable: false)?.wholeText == true)
    }

    /// Reviewer 30-2: a skipped number is asked for at once, and her text is put together by number.
    @Test func aSkippedNumberIsAskedForAtOnceAndTextGoesByNumber() {
        var receiver = ReplyReceiver()
        receiver.begin("turn")
        var parts = ReplyScript().parts
        for i in parts.indices {
            parts[i].part = i
            parts[i].lastPart = i == parts.count - 1
        }
        var shown = ""
        let first = receiver.receive(parts[0], at: 1)
        shown += first.textDelta
        #expect(first.ask == nil)
        let skipped = receiver.receive(parts[2], at: 2)  // part 1 lost
        #expect(skipped.ask == .resume(id: "turn", after: 0, voiceAfter: -1, timestamp: 2))
        #expect(skipped.textDelta.isEmpty)  // "it's a " waits for the part before it
        shown += receiver.receive(parts[1], at: 2.1).textDelta
        #expect(shown == "Hi there, it's a ")
        // Stalled after the text: asked again one second after the last part, then less often.
        _ = receiver.receive(parts[3], at: 3)
        #expect(receiver.tick(at: 3.5).ask == nil)
        #expect(receiver.tick(at: 4).ask != nil)
        #expect(receiver.tick(at: 5).ask == nil)
        #expect(receiver.tick(at: 6).ask != nil)
    }

    /// The order of a queued whole text and the Watch's ask is a rule: the whole text ends a turn only when no part
    /// can still come.
    @Test func theWholeTextEndsTheTurnOnlyWhenNoPartCanCome() {
        var receiver = ReplyReceiver()
        receiver.begin("turn")
        var whole = ReplyScript().parts[4]
        whole.textChunk = ReplyScript.wholeText
        whole.part = 4
        whole.wholeText = true
        let step = receiver.receive(whole, at: 10)
        #expect(step.textReplaced == ReplyScript.wholeText && step.textNowFinal && step.endWithText == nil)
        #expect(step.ask != nil)
        #expect(receiver.tick(at: 14).endWithText == nil)  // the ask may still be answered
        #expect(receiver.tick(at: 15).endWithText == ReplyScript.wholeText)  // unanswered for 5 s: nothing can come
        var gone = ReplyReceiver()
        gone.begin("turn")
        _ = gone.receive(whole, at: 10)
        #expect(gone.phoneGone(id: "turn", at: 10.2).endWithText == ReplyScript.wholeText)
    }

    @Test func theIPhoneKeepsHerTextAcrossARelaunchButNotHerVoice() throws {
        var ledger = ReplyLedger()
        for chunk in ReplyScript().parts.prefix(3) { _ = ledger.stamp(chunk, at: 0) }
        let kept = try #require(ledger.kept)
        let data = try JSONEncoder().encode(kept)
        #expect(!String(decoding: data, as: UTF8.self).contains("AQID"))  // no voice bytes on disk
        var restored = ReplyLedger(restoring: try JSONDecoder().decode(ReplyLedger.Kept.self, from: data), at: 5)
        let sent = restored.resend(id: "turn", after: -1, at: 5).parts
        #expect(sent.first?.wholeText == true && sent.first?.textChunk == "Hi there, it's a ")  // her kept text, whole
        let parts = sent.filter { !$0.wholeText }
        #expect(parts.count == 4)  // the three kept, and a closing part
        #expect(parts.map(\.textChunk).joined() == "Hi there, it's a ")
        #expect(parts.last?.lastPart == true && parts.last?.textIsFinal == true)
        #expect(parts.allSatisfy { $0.audioChunk == nil || $0.audioChunk!.isEmpty })
    }

    @Test func withNoDropAllVoiceIsPlayedAndNothingGoesByUserInfo() {
        let result = LinkSimulation(LinkScenario(name: "clean")).run()
        #expect(result.text == ReplyScript.wholeText && result.voicePlayed == [0, 1, 2, 3] && result.userInfoSent == 0)
        #expect(result.asks == 0 && result.phoneLetGo && result.passes)
    }

    /// The judge: 30 scripted drops. The Watch goes away (wrist down: suspended, not reachable) before each part, and
    /// comes back at each point after.
    @Test func thirtyOfThirtyScriptedDropsEndWithTheWholeReply() {
        let cases = LinkScenario.drops
        #expect(cases.count == 30)
        let passed = cases.filter { scenario in
            let result = LinkSimulation(scenario).run()
            if !result.passes { Issue.record("failed: \(scenario.name) -> \(result)") }
            return result.passes
        }.count
        #expect(passed == 30)
        print("watch-real drops: \(passed) of \(cases.count) whole")
    }

    /// The reviewer's groups (Round 30), modelled here: one failed send with the Watch awake, the link down for one
    /// part, a wrist down under 2 s, a wrist down to the end, a Watch relaunch, an iPhone relaunch, a duplicate, a
    /// swap, a turn the iPhone no longer has, and a wrist back 90 s or an hour late.
    @Test func fortyFourOfFortyFourLinkCasesEndWhole() {
        let cases = LinkScenario.reviewerGroups
        #expect(cases.count == 44)
        var byGroup: [String: (Int, Int)] = [:]
        for scenario in cases {
            let result = LinkSimulation(scenario).run()
            let group = String(scenario.name.prefix { $0 != "#" })
            var g = byGroup[group, default: (0, 0)]
            g.1 += 1
            if result.passes { g.0 += 1 } else { Issue.record("failed: \(scenario.name) -> \(result)") }
            if group == "send-fails-awake" || group == "duplicate" || group == "swapped" {
                // 30-1: with the Watch awake nothing goes by transferUserInfo and none of her voice is cut; 34-3: but
                // the last part's failed send does send the whole text, since no later part shows the Watch a gap.
                let lastFailed = scenario.failSends.contains(ReplyScript().parts.count - 1)
                #expect(result.userInfoSent == (lastFailed ? 1 : 0) && result.voicePlayed.sorted() == [0, 1, 2, 3], "\(scenario.name)")
            }
            #expect(result.cardShownWhereDue, "34: no crisis card in \(scenario.name)")
            byGroup[group] = g
        }
        let passed = byGroup.values.reduce(0) { $0 + $1.0 }
        #expect(passed == 44)
        print("watch-real link cases: \(passed) of 44; " + byGroup.keys.sorted().map { "\($0) \(byGroup[$0]!.0)/\(byGroup[$0]!.1)" }.joined(separator: ", "))
    }

    // MARK: - Round 34 (fable-review-app on b5d31518)

    /// 34-1: the last part (with the care) comes before an earlier part, which is then recovered and completes her
    /// text. The card is the reply's: it shows, whichever part completed her text.
    @Test func theCardShowsWhenTheLastPartCameBeforeARecoveredOne() {
        var ledger = ReplyLedger()
        var receiver = ReplyReceiver()
        receiver.begin("turn")
        var sent: [TalkReplyChunk] = []
        for chunk in ReplyScript(careOnlyLast: true).parts { sent.append(ledger.stamp(chunk, at: 0).chunk) }
        var careSeenAt: Int?
        for (i, part) in sent.enumerated() where i != 4 {  // part 4 (her text's end) is lost
            let step = receiver.receive(part, at: Double(i))
            if step.careArrived != nil { careSeenAt = i }
        }
        #expect(careSeenAt == 6 && receiver.care == ReplyScript.care)
        let recovered = ledger.resend(id: "turn", after: 3, at: 7).parts.first { $0.part == 4 }
        let step = receiver.receive(try! #require(recovered), at: 7)
        #expect(step.textNowFinal)
        #expect(recovered?.care == ReplyScript.care, "a resend carries the reply's care")
        #expect(receiver.care == ReplyScript.care, "the Watch shows the card from any part")
    }

    /// 34-1, every order: the care on the last part shows for any delivery order of the seven parts' first sends
    /// (5,040 orders), whichever part completes her text.
    @Test func theCardShowsForEveryOrderOfTheParts() {
        var ledger = ReplyLedger()
        var parts: [TalkReplyChunk] = []
        for chunk in ReplyScript(careOnlyLast: true).parts { parts.append(ledger.stamp(chunk, at: 0).chunk) }  // the hard case
        var orders = 0
        var shown = 0
        func permute(_ rest: [Int], _ order: [Int]) {
            guard !rest.isEmpty else {
                orders += 1
                var receiver = ReplyReceiver()
                receiver.begin("turn")
                var textShown = false
                var card: CareNotice?
                for i in order {
                    let step = receiver.receive(parts[i], at: 1)
                    if step.careArrived != nil, textShown { card = receiver.care }
                    if step.textNowFinal || step.endWithText != nil { textShown = true; card = receiver.care }
                }
                if card == ReplyScript.care, receiver.settled { shown += 1 }
                return
            }
            for (k, i) in rest.enumerated() {
                var left = rest
                left.remove(at: k)
                permute(left, order + [i])
            }
        }
        permute(Array(parts.indices), [])
        #expect(orders == 5_040 && shown == 5_040)
    }

    /// 34-2: the iPhone relaunched after the last part: the kept text keeps the reply's care, mode and fallback, and
    /// the whole text and every resent part carry them. A kept turn from an older build (no care) still loads.
    @Test func theKeptTextKeepsTheCard() throws {
        var ledger = ReplyLedger()
        var parts = ReplyScript().parts
        parts[0].mode = .phone
        parts[2].fallback = true
        for chunk in parts { _ = ledger.stamp(chunk, at: 0) }
        let data = try JSONEncoder().encode(try #require(ledger.kept))
        var restored = ReplyLedger(restoring: try JSONDecoder().decode(ReplyLedger.Kept.self, from: data), at: 5)
        let sent = restored.resend(id: "turn", after: -1, at: 5).parts
        let whole = try #require(sent.first)
        #expect(whole.wholeText && whole.care == ReplyScript.care && whole.mode == .phone && whole.fallback)
        #expect(sent.allSatisfy { $0.care == ReplyScript.care && $0.mode == .phone })
        var older = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in ["care", "mode", "fallback", "error"] { older[key] = nil }
        let oldKept = try JSONDecoder().decode(ReplyLedger.Kept.self, from: JSONSerialization.data(withJSONObject: older))
        #expect(oldKept.care == nil && ReplyLedger(restoring: oldKept).kept?.entries.count == 7)
    }

    /// 34-4: a reply ended by "gone", or by the unanswered ask, still knows its care.
    @Test func aReplyEndedByGoneOrTheWaitKeepsItsCard() {
        var ledger = ReplyLedger()
        var sent: [TalkReplyChunk] = []
        for chunk in ReplyScript().parts { sent.append(ledger.stamp(chunk, at: 0).chunk) }
        var whole = sent[6]  // the whole text, as the iPhone makes it once a part was missed
        whole.textChunk = ReplyScript.wholeText
        whole.wholeText = true
        whole.part = 4
        for end in ["gone", "wait"] {
            var receiver = ReplyReceiver()
            receiver.begin("turn")
            _ = receiver.receive(sent[0], at: 1)
            _ = receiver.receive(whole, at: 2)
            let step = end == "gone" ? receiver.phoneGone(id: "turn", at: 3) : receiver.tick(at: 2 + ReplyReceiver.answerWait)
            #expect(step.endWithText == ReplyScript.wholeText && receiver.care == ReplyScript.care, "\(end)")
        }
        // And the iPhone's whole text carries the care even when her text ended before the part that had it.
        var early = ReplyLedger()
        for chunk in ReplyScript().parts { _ = early.stamp(chunk, at: 0) }
        #expect(early.dropped(id: "turn", reachable: false)?.care == ReplyScript.care)
    }

    /// 34-3: a one-part reply whose only send fails while the Watch is awake is not lost: no later part shows the
    /// Watch a gap, so the iPhone sends the whole text, and the Watch ends whole, with its card.
    @Test func aOnePartReplyWhoseSendFailsAwakeIsNotLost() {
        var ledger = ReplyLedger()
        let only = ledger.stamp(ReplyScript(onePart: true).parts[0], at: 0).chunk
        #expect(only.lastPart)
        #expect(ledger.dropped(id: "turn", lastPart: false, reachable: true) == nil)  // a part before the last: asked for
        #expect(ledger.dropped(id: "turn", lastPart: true, reachable: true)?.textChunk == ReplyScript.oneLine)
        for scenario in LinkScenario.onePart {
            let result = LinkSimulation(scenario).run()
            if !result.passes { Issue.record("failed: \(scenario.name) -> \(result)") }
        }
    }

    /// 38-8: the iPhone's stop ending (a stop phrase took a Watch turn) is one part through the ledger like every
    /// ending: numbered, kept, and as the turn's last part its failed send sends it whole by transferUserInfo. A
    /// dropped stop ending is resent, and the Watch leaves "thinking" in every case, with no text, voice or card.
    @Test func aDroppedStopEndingIsResentAndTheWatchLeavesThinking() {
        var ledger = ReplyLedger()
        let stop = ledger.stamp(StopEnding.watchMessage(.endTalk, id: "turn", sessionId: "s", timestamp: 0), at: 0).chunk
        #expect(stop.part == 0 && stop.lastPart)
        let whole = ledger.dropped(id: "turn", lastPart: true, reachable: true)
        #expect(whole?.error == "interrupted" && whole?.textIsFinal == true && whole?.wholeText == true)
        // The phrase that took the turn rides the whole-text copy too (the lead, at the seam with talk-flow): the
        // Watch ends or reopens its Voice Chat from it (StopEnding.talkInput), also when the first send was lost.
        #expect(whole?.stopPhrase == .endTalk && whole.flatMap(StopEnding.talkInput(after:)) != nil)
        #expect(ledger.resend(id: "turn", after: -1, at: 1) == .parts([stop]))
        for scenario in LinkScenario.stopEnding {
            let result = LinkSimulation(scenario).run()
            #expect(result.passes && result.stopEnded, "\(scenario.name): \(result)")
        }
        let failed = LinkSimulation(LinkScenario.stopEnding[1]).run()
        #expect(failed.userInfoSent == 1)
    }

    /// 38-9: which phrase took the turn survives every way the stop ending can reach the Watch: the numbered part,
    /// the whole-text copy after a lost send, and the kept copy an iPhone relaunch resends. The Watch hands it to
    /// Voice Chat once ("stop": listen again; "that's all": end), never twice when both copies arrive.
    @Test func theStopPhraseReachesTheWatchOnceByEveryPath() throws {
        for phrase in [StopPhrase.Outcome.stopVoice, .endTalk] {
            let want = try #require(StopEnding.talkInput(after: StopEnding.watchMessage(phrase, id: "t", sessionId: "s", timestamp: 0)))
            for var scenario in LinkScenario.stopEnding {
                scenario.script.stopPhrase = phrase
                let result = LinkSimulation(scenario).run()
                #expect(result.passes && result.stopEnded, "\(phrase) \(scenario.name): \(result)")
                #expect(result.stopInputs == [want], "\(phrase) \(scenario.name): \(result.stopInputs)")
            }
            // The kept copy: an iPhone relaunched before the Watch confirmed resends the end with its phrase.
            var ledger = ReplyLedger()
            _ = ledger.stamp(StopEnding.watchMessage(phrase, id: "turn", sessionId: "s", timestamp: 0), at: 0)
            let kept = try #require(ledger.kept)
            #expect(kept.stopPhrase == phrase.rawValue)
            let decoded = try JSONDecoder().decode(ReplyLedger.Kept.self, from: JSONEncoder().encode(kept))
            var restored = ReplyLedger(restoring: decoded, at: 1)
            guard case .parts(let parts) = restored.resend(id: "turn", after: -1, at: 1) else { Issue.record("gone"); continue }
            #expect(parts.count == 1 && parts[0].error == "interrupted" && parts[0].stopPhrase == phrase)
            #expect(StopEnding.talkInput(after: parts[0]) == want)
            // The whole-text copy after a lost send, from a restored ledger too.
            #expect(restored.dropped(id: "turn", lastPart: true, reachable: true)?.stopPhrase == phrase)
        }
        // A kept copy from before 38-9 (no phrase) resends its end as a stopped turn's, with no phrase: a Stop tap.
        let old = #"{"id":"turn","sessionId":"s","avatarState":"idle","entries":[{"text":"","textIsFinal":true,"audioIsFinal":true,"lastPart":true}],"error":"interrupted"}"#
        var restored = ReplyLedger(restoring: try JSONDecoder().decode(ReplyLedger.Kept.self, from: Data(old.utf8)), at: 1)
        guard case .parts(let parts) = restored.resend(id: "turn", after: -1, at: 1) else { Issue.record("gone"); return }
        #expect(parts[0].error == "interrupted" && parts[0].stopPhrase == nil && StopEnding.talkInput(after: parts[0]) == nil)
    }

    /// Round 40-1: the card is on screen at every moment her flagged text is, while she is still answering too, not
    /// only at the end: every receiver step of the 142 cases (the 44, the 30 drops, one-part, cut, +userInfoLast).
    @Test func theCardIsOnScreenAtEveryMomentHerFlaggedTextIs() {
        var cases = LinkScenario.reviewerGroups + LinkScenario.drops + LinkScenario.onePart + LinkScenario.cut
        cases += cases.filter { $0.away != nil }.map { var c = $0; c.name += "+userInfoLast"; c.userInfoLast = true; return c }
        var moments = 0
        for scenario in cases {
            let result = LinkSimulation(scenario).run()
            moments += result.moments
            #expect(result.textWithoutCard == 0, "\(scenario.name): \(result.textWithoutCard) moments with text and no card")
        }
        #expect(cases.count == 142 && moments > 142 * 7)
        print("watch-real 40-1: \(cases.count) cases, \(moments) screen moments, text without its card in none")
    }

    /// Round 37-1: whenever any text of a flagged turn shows, its card shows: the iPhone relaunched before her last
    /// part (at every part), cut by gone (the iPhone's next turn), both sides relaunched, and the 44 and the 30 drops.
    @Test func aFlaggedTurnShowsItsCardWheneverAnyTextShows() {
        var cases = LinkScenario.reviewerGroups + LinkScenario.drops + LinkScenario.onePart + LinkScenario.cut
        cases += cases.filter { $0.away != nil }.map { var c = $0; c.name += "+userInfoLast"; c.userInfoLast = true; return c }
        var shown = 0
        var byClass: [String: (Int, Int)] = [:]
        for scenario in cases {
            let result = LinkSimulation(scenario).run()
            let group = String(scenario.name.prefix { $0 != "#" })
            var g = byClass[group, default: (0, 0)]
            g.1 += 1
            if result.text.isEmpty || result.card == ReplyScript.care { g.0 += 1; shown += 1 } else {
                Issue.record("no card beside her text: \(scenario.name) -> \(result)")
            }
            byClass[group] = g
        }
        #expect(shown == cases.count)
        for scenario in LinkScenario.cut {
            let result = LinkSimulation(scenario).run()
            #expect(!result.text.isEmpty && result.text == result.expectedText, "\(scenario.name): \(result)")
        }
        print("watch-real 37-1: card where any text shows \(shown) of \(cases.count); "
              + byClass.keys.sorted().map { "\($0) \(byClass[$0]!.0)/\(byClass[$0]!.1)" }.joined(separator: ", "))
    }

    /// Round 37-1 on the iPhone: the stream's first part carries the turn's verdict when the door screened it first,
    /// and a Bridge care event that comes later rides on the parts after it.
    @Test func theStreamsFirstPartCarriesTheVerdict() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.screened = ReplyScript.care
        let held = relay.consume(.text("Hi there, "), now: 1)  // message E: her words wait until they are whole and checked
        let first = relay.consume(.done(StreamDone(text: "Hi there, you.")), now: 1)
        #expect(held.isEmpty && !first.contains { $0.textChunk.contains("Hi there") })
        #expect(!first.isEmpty && first.allSatisfy { $0.care?.showsCard == true })
        var plain = StreamRelay(id: "u", sessionId: "s")
        #expect(plain.consume(.text("Hello. "), now: 1).allSatisfy { $0.care == nil })
        var off = StreamRelay(id: "v", sessionId: "s")
        off.screened = ReplyScript.care
        off.crisisCard = false
        _ = off.consume(.text("Hello. "), now: 1)
        let cardless = off.consume(.done(StreamDone(text: "Hello.")), now: 1)
        #expect(!cardless.isEmpty && cardless.allSatisfy { $0.care == nil }, "the switch off: no card")
    }

    /// The old stream (care on the last chunk alone): what the ledger and the Watch still do with it. A card once
    /// shown is never taken back by a part with none or a weaker one.
    @Test func aCardIsNeverTakenBackByALaterPart() {
        var receiver = ReplyReceiver()
        receiver.begin("turn")
        var ledger = ReplyLedger()
        var parts: [TalkReplyChunk] = []
        for chunk in ReplyScript(careOnlyLast: true).parts { parts.append(ledger.stamp(chunk, at: 0).chunk) }
        _ = receiver.receive(parts[6], at: 1)
        var weaker = parts[0]
        weaker.care = CareNotice(categories: [], kind: "medical", notes: ["medical"])
        _ = receiver.receive(weaker, at: 2)
        #expect(receiver.care == ReplyScript.care)
        _ = ledger.stamp(weaker, at: 3)
        #expect(ledger.care == ReplyScript.care)
        for scenario in LinkScenario.reviewerGroups.map({ var c = $0; c.script.careOnlyLast = true; return c }) {
            let result = LinkSimulation(scenario).run()
            if !result.passes { Issue.record("old stream: \(scenario.name) -> \(result)") }
        }
    }

    @Test func aLateAnswerAfterTooLongIsStillShown() {
        var talk = TalkMachine()
        talk.handle(.typedSent, now: 0)
        talk.handle(.tick, now: TalkMachine.giveUpAfter + 1)
        #expect(talk.state == .failed(.tooSlow))
        talk.handle(.reply(text: "Here I am.", hasAudio: false, fallback: false), now: 50)
        #expect(talk.state == .speaking(text: "Here I am.", fallback: true))
        var again = TalkMachine()
        again.handle(.typedSent, now: 0)
        again.handle(.tick, now: TalkMachine.giveUpAfter + 1)
        again.handle(.wholeTextShown(text: "Here I am."), now: 50)
        #expect(again.state == .idle)
        var resumed = TalkMachine()
        resumed.handle(.typedSent, now: 0)
        resumed.handle(.linkResumed, now: 100)
        resumed.handle(.tick, now: 100.5)
        #expect(resumed.state == .thinking(since: 100, slow: false))
        var reopened = TalkMachine()
        reopened.handle(.reopened, now: 7)
        #expect(reopened.state == .thinking(since: 7, slow: true))
    }
}

extension ReplyLedger.Resend {
    var parts: [TalkReplyChunk] { if case .parts(let p) = self { p } else { [] } }
    var count: Int { parts.count }
}

// MARK: - the fake link

/// Her reply as the iPhone streams it: text and voice parts interleaved, the text final at part 4, the voice's end last.
/// Round 37-1: the crisis care rides on every chunk from the first, as StreamRelay sends it now (the verdict is known
/// before her first word); `careOnlyLast` is the old stream (Round 34), care on the last chunk alone. `onePart`: a
/// reply of one text part, final, with no voice (34-3).
struct ReplyScript {
    static let wholeText = "Hi there, it's a made-up line."
    static let oneLine = "Just one made-up line."
    static let care = CareNotice(categories: [.selfHarm], sources: ["phrase"])
    var onePart = false
    /// 38-8: a stop phrase took the turn: its one message is the iPhone's StopEnding (no text, no voice, no card).
    var stopEnding = false
    var stopPhrase: StopPhrase.Outcome = .stopVoice
    var care: CareNotice? = ReplyScript.care
    var careOnlyLast = false
    var text: String { stopEnding ? "" : onePart ? Self.oneLine : Self.wholeText }
    var voices: [Int] { onePart || stopEnding ? [] : [0, 1, 2, 3] }
    var parts: [TalkReplyChunk] {
        if stopEnding { return [StopEnding.watchMessage(stopPhrase, id: "turn", sessionId: "s", timestamp: 0)] }
        if onePart {
            var only = TalkReplyChunk(id: "turn", sessionId: "s", textChunk: Self.oneLine, textIsFinal: true, audioChunk: nil,
                                      audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: "happy",
                                      fallback: false, error: "", timestamp: 0)
            only.care = care
            return [only]
        }
        var all = standard
        for i in all.indices where !careOnlyLast || i == all.count - 1 { all[i].care = care }
        return all
    }
    private var standard: [TalkReplyChunk] {
        func text(_ s: String, final: Bool) -> TalkReplyChunk {
            TalkReplyChunk(id: "turn", sessionId: "s", textChunk: s, textIsFinal: final, audioChunk: nil, audioChunkIndex: 0,
                           audioTotalChunks: -1, audioIsFinal: false, avatarState: "happy", fallback: false, error: "", timestamp: 0)
        }
        func voice(_ i: Int, final: Bool) -> TalkReplyChunk {
            TalkReplyChunk(id: "turn", sessionId: "s", textChunk: "", textIsFinal: false, audioChunk: Data([UInt8(i), 1, 2, 3]),
                           audioChunkIndex: i, audioTotalChunks: final ? 4 : -1, audioIsFinal: final, avatarState: "happy",
                           fallback: false, error: "", timestamp: 0)
        }
        return [text("Hi there, ", final: false), voice(0, final: false), text("it's a ", final: false), voice(1, final: false),
                text("made-up line.", final: true), voice(2, final: false), voice(3, final: true)]
    }
}

/// One scripted run. The iPhone sends part i at 3 + 0.5 i seconds.
struct LinkScenario {
    var name: String
    /// The first send of these parts fails while the Watch is awake and reachable.
    var failSends: Set<Int> = []
    /// The link is down (the Watch app runs; neither side reaches the other) for these parts; reachability comes
    /// back after the last of them.
    var linkDown: ClosedRange<Int>?
    /// The Watch is suspended (wrist down) from just before part `from` until `back`.
    var away: (from: Int, back: Back)?
    /// The Watch app is relaunched just before this part; it runs again a second later.
    var watchRelaunch: Int?
    /// The iPhone app is relaunched just after this part was sent: nothing more of the reply is made.
    var phoneRelaunch: Int?
    /// This part is delivered twice.
    var duplicate: Int?
    /// This part and the next are delivered in the other order.
    var swap: Int?
    /// The iPhone begins another turn while the Watch is away from part 5: the Watch's ask finds nothing.
    var phoneMovesOn = false
    /// The queued whole text is delivered after the Watch's ask and its answer.
    var userInfoLast = false
    var script = ReplyScript()

    enum Back: Equatable {
        /// 1.5 s later: under the Watch's 2 s suspended gap.
        case quickly
        case afterNextPart
        case afterTextFinal
        /// 10 s after the last part.
        case afterLast
        /// Long after the last part.
        case after(seconds: TimeInterval)
        case flaps
    }

    static var drops: [LinkScenario] {
        var out: [LinkScenario] = []
        for part in 0...6 {
            for back in [Back.afterNextPart, .afterTextFinal, .afterLast, .after(seconds: 60)] {
                out.append(LinkScenario(name: "drop#\(part)-\(back)", away: (part, back)))
            }
        }
        out.append(LinkScenario(name: "drop#flaps", away: (1, .flaps)))
        out.append(LinkScenario(name: "drop#userInfoLast", away: (2, .afterTextFinal), userInfoLast: true))
        return out
    }

    /// 34-3: the one-part reply through the link's troubles.
    static var onePart: [LinkScenario] {
        let one = ReplyScript(onePart: true)
        return [LinkScenario(name: "one-part#send-fails-awake", failSends: [0], script: one),
                LinkScenario(name: "one-part#link-down", linkDown: 0...0, script: one),
                LinkScenario(name: "one-part#wrist-down", away: (0, .afterLast), script: one),
                LinkScenario(name: "one-part#watch-relaunched", watchRelaunch: 0, script: one),
                LinkScenario(name: "one-part#phone-relaunched", phoneRelaunch: 0, script: one),
                LinkScenario(name: "one-part#clean", script: one)]
    }

    /// 38-8: the iPhone's stop ending through the link's troubles. It goes through the ledger like every ending.
    static var stopEnding: [LinkScenario] {
        let stop = ReplyScript(stopEnding: true, care: nil)
        return [LinkScenario(name: "stop#clean", script: stop),
                LinkScenario(name: "stop#send-fails-awake", failSends: [0], script: stop),
                LinkScenario(name: "stop#link-down", linkDown: 0...0, script: stop),
                LinkScenario(name: "stop#wrist-down", away: (0, .afterLast), script: stop),
                LinkScenario(name: "stop#wrist-down-quickly", away: (0, .quickly), script: stop),
                LinkScenario(name: "stop#watch-relaunched", watchRelaunch: 0, script: stop),
                LinkScenario(name: "stop#phone-relaunched", phoneRelaunch: 0, script: stop),
                LinkScenario(name: "stop#duplicate", duplicate: 0, script: stop),
                LinkScenario(name: "stop#wrist-down+userInfoLast", away: (0, .afterLast), userInfoLast: true, script: stop),
                LinkScenario(name: "stop#wrist-down+phone-relaunched", away: (0, .afterLast), phoneRelaunch: 0, script: stop),
                LinkScenario(name: "stop#wrist-down+phone-relaunched+userInfoLast", away: (0, .afterLast), phoneRelaunch: 0,
                             userInfoLast: true, script: stop),
                LinkScenario(name: "stop#watch-relaunched+phone-relaunched", watchRelaunch: 0, phoneRelaunch: 0, script: stop)]
    }

    /// 37-1: a reply cut before its last part.
    static var cut: [LinkScenario] {
        var out: [LinkScenario] = []
        for k in 0...5 { out.append(LinkScenario(name: "phone-relaunched-before-last#\(k)", phoneRelaunch: k)) }
        for k in [1, 3, 5] { out.append(LinkScenario(name: "both-relaunched#\(k)", watchRelaunch: k, phoneRelaunch: k)) }
        out.append(LinkScenario(name: "cut-by-gone#5", away: (5, .afterLast), phoneMovesOn: true))
        out.append(LinkScenario(name: "cut-by-gone#2", away: (2, .afterLast), phoneMovesOn: true))
        return out
    }

    static var reviewerGroups: [LinkScenario] {
        var out: [LinkScenario] = []
        for k in 0...6 { out.append(LinkScenario(name: "send-fails-awake#\(k)", failSends: [k])) }
        for k in 0...6 { out.append(LinkScenario(name: "link-down-one-part#\(k)", linkDown: k...k)) }
        for k in 0...6 { out.append(LinkScenario(name: "wrist-down-under-2s#\(k)", away: (k, .quickly))) }
        for k in 0...6 { out.append(LinkScenario(name: "wrist-down-to-end#\(k)", away: (k, .afterLast))) }
        for k in [1, 3, 5] { out.append(LinkScenario(name: "watch-relaunched#\(k)", watchRelaunch: k)) }
        for k in [4, 5, 6] { out.append(LinkScenario(name: "phone-relaunched#\(k)", phoneRelaunch: k)) }
        for k in [1, 4, 6] { out.append(LinkScenario(name: "duplicate#\(k)", duplicate: k)) }
        for k in [0, 3, 5] { out.append(LinkScenario(name: "swapped#\(k)", swap: k)) }
        out.append(LinkScenario(name: "gone-turn#5", away: (5, .afterLast), phoneMovesOn: true))
        out.append(LinkScenario(name: "late#1-90s", away: (1, .after(seconds: 90))))
        out.append(LinkScenario(name: "late#3-1h", away: (3, .after(seconds: 3_600))))
        out.append(LinkScenario(name: "late#5-90s", away: (5, .after(seconds: 90))))
        return out
    }
}

/// The iPhone and the Watch joined by a link. While the Watch is away its app is suspended: no ticks, nothing
/// received, its sends fail; transferUserInfo waits in a queue and is delivered when the app runs again.
struct LinkSimulation {
    let scenario: LinkScenario
    var script: ReplyScript { scenario.script }

    struct Result: CustomStringConvertible {
        var text = ""
        var saidTooLong = false
        /// A voice index played twice (across Watch relaunches too).
        var spokenTwice = 0
        /// Her text completed more than once in one Watch process.
        var textShownTwice = 0
        var voicePlayed: [Int] = []
        /// Voice older than 60 s that played.
        var staleVoice = 0
        var userInfoSent = 0
        var wholeTextCame = false
        /// 40-1: screen moments seen (every receiver step applied), and those with her flagged text and no card.
        var moments = 0
        var textWithoutCard = 0
        /// The Watch took the iPhone's stop ending (38-8).
        var stopEnded = false
        /// What the stop ending told Voice Chat (38-9): once, whichever copy came first.
        var stopInputs: [TalkInput] = []
        var asks = 0
        var phoneLetGo = false
        var watchAtRest = false
        var expectedText = ReplyScript.wholeText
        var expectedVoice = [0, 1, 2, 3]
        var mustLetGo = true
        /// Round 34: the crisis card the Watch shows beside her reply, and the one due (nil: none due).
        var card: CareNotice?
        var expectedCard: CareNotice?
        var cardShownWhereDue: Bool { card == expectedCard }

        var passes: Bool {
            text == expectedText && !saidTooLong && spokenTwice == 0 && textShownTwice == 0 && staleVoice == 0
                && (voicePlayed.sorted() == expectedVoice || wholeTextCame || expectedText != ReplyScript.wholeText)
                && watchAtRest && (phoneLetGo || !mustLetGo) && cardShownWhereDue
        }

        var description: String {
            "text=\"\(text)\" tooLong=\(saidTooLong) twice=\(spokenTwice)/\(textShownTwice) voice=\(voicePlayed) stale=\(staleVoice) "
                + "userInfo=\(userInfoSent) whole=\(wholeTextCame) asks=\(asks) letGo=\(phoneLetGo) rest=\(watchAtRest) "
                + "card=\(card != nil)/\(expectedCard != nil)"
        }
    }

    /// The Watch app: one process. A relaunch starts a new one from what it kept on disk (the open turn).
    struct WatchApp {
        var talk = TalkMachine()
        var receiver = ReplyReceiver()
        var voice = ReplyVoiceQueue(bytesPerSecond: 8)  // a voice chunk of 4 bytes plays for 0.5 s
        var shown = ""
        var textFinals = 0
        var finishedVoice = false
        var lastTick: TimeInterval = 0
        /// The crisis card on screen (WatchViewModel.lastCare).
        var card: CareNotice?
    }

    private var phone = ReplyLedger()
    private var phoneKept: ReplyLedger.Kept?
    private var phoneDead = false
    private var stampedAt: [Int: TimeInterval] = [:]  // voice index -> when the iPhone first stamped it
    private var userInfo: [TalkReplyChunk] = []
    private var watch = WatchApp()
    private var openTurnOnDisk: ReplyReceiver.OpenTurn?
    private var running = true
    private var linkUp = true
    private var held: TalkReplyChunk?  // a swapped part, delivered after the next
    private var result = Result()
    private var now: TimeInterval = 0

    init(_ scenario: LinkScenario) {
        self.scenario = scenario
    }

    func run() -> Result {
        var sim = self
        return sim.play()
    }

    private var reachable: Bool { running && linkUp }

    private mutating func play() -> Result {
        watch.receiver.begin("turn", at: 0)
        watch.talk.handle(.typedSent, now: 0)
        let parts = script.parts
        let sendAt = { (i: Int) in 3 + 0.5 * Double(i) }
        let lastSend = sendAt(parts.count - 1)
        var awayAgain: Int?
        var backAt: TimeInterval?
        for (i, chunk) in parts.enumerated() {
            advance(to: sendAt(i) - 0.01)
            if i == scenario.watchRelaunch { relaunchWatch() }
            if let away = scenario.away, away.from == i {
                goAway()
                switch away.back {
                case .quickly: backAt = sendAt(i) + 1.5
                case .afterLast: backAt = lastSend + 10
                case .after(let s): backAt = lastSend + s
                default: break
                }
            }
            if i == awayAgain { goAway() }
            if scenario.linkDown?.lowerBound == i { linkUp = false }
            if let back = backAt, back <= sendAt(i) { comeBack(); backAt = nil }
            advance(to: sendAt(i))
            if scenario.phoneMovesOn, i == 6 {
                var other = chunk
                other.id = "next"
                _ = phone.stamp(other, at: now)  // a turn of the iPhone's own: the ledger keeps only one
            } else if !phoneDead {
                phoneSend(chunk, index: i)
            }
            if i == scenario.phoneRelaunch { relaunchPhone() }
            if let away = scenario.away, !running {
                let isFinalByNow = parts[...i].contains(where: \.textIsFinal)
                switch away.back {
                case .afterNextPart where i == away.from, .flaps where i == away.from:
                    comeBack()
                    if away.back == .flaps { awayAgain = i + 2 }
                case .flaps where awayAgain != nil && i == parts.count - 1: comeBack()
                case .afterTextFinal where isFinalByNow: comeBack()
                default: break
                }
            }
            if scenario.linkDown?.upperBound == i { advance(to: sendAt(i) + 0.2); linkUp = true; watchResumed(gap: false) }
            if i == scenario.watchRelaunch { advance(to: sendAt(i) + 1); relaunchedWatchRuns() }
        }
        if let back = backAt { advance(to: back); comeBack() }
        if !running { advance(to: lastSend + 10); comeBack() }
        advance(to: now + 20)  // her voice ends, the Watch settles
        result.text = watch.shown
        result.card = watch.card
        result.expectedText = script.text
        result.expectedVoice = script.voices
        result.expectedCard = script.care
        result.phoneLetGo = phone.confirmed || phone.turnId == nil  // a relaunched iPhone with nothing kept holds nothing
        result.watchAtRest = !TurnEndWatch.inTurn(watch.talk.state)
        if let k = scenario.phoneRelaunch, !script.parts[...k].contains(where: \.textIsFinal) {
            result.expectedText = script.parts[...k].map(\.textChunk).joined()
        }
        if let k = scenario.phoneRelaunch, !script.parts[...k].contains(where: { $0.care != nil }) {
            result.expectedCard = nil  // the part that carried it was never made: no card is due (old stream only)
        }
        if scenario.phoneMovesOn {
            result.mustLetGo = false
            if script.careOnlyLast { result.expectedCard = nil }  // the old stream: the part with the care was never made
        }
        return result
    }

    // MARK: iPhone

    private mutating func phoneSend(_ chunk: TalkReplyChunk, index: Int) {
        let stamped = phone.stamp(chunk, at: now)
        phoneKept = phone.kept
        if chunk.audioChunk != nil, stampedAt[chunk.audioChunkIndex] == nil { stampedAt[chunk.audioChunkIndex] = now }
        let failsAwake = scenario.failSends.contains(index)
        guard reachable, !failsAwake else {
            if let whole = phone.dropped(id: chunk.id, lastPart: stamped.chunk.lastPart, reachable: failsAwake && reachable) {
                userInfo.append(whole)
                result.userInfoSent += 1
            }
            return
        }
        if scenario.swap == index {
            held = stamped.chunk
            return
        }
        watchReceive(stamped.chunk)
        if scenario.duplicate == index { watchReceive(stamped.chunk) }
        if let swapped = held, scenario.swap == index - 1 {
            held = nil
            watchReceive(swapped)
        }
    }

    private mutating func phoneGot(_ link: ReplyLinkMessage) {
        guard reachable else { return }  // the Watch's sendMessage fails
        switch link {
        case .resume(let id, let after, let voiceAfter, _):
            result.asks += 1
            switch phone.resend(id: id, after: after, voiceAfter: voiceAfter, at: now) {
            case .parts(let parts): for part in parts where reachable { watchReceive(part) }
            case .gone: watchGone(id)
            }
        case .confirm(let id, let through, _):
            phone.confirm(id: id, through: through)
            phoneKept = phone.kept
        case .gone:
            break
        }
    }

    /// The Watch's chunk_missing: the iPhone's relay sends that voice chunk again (it keeps its number).
    private mutating func phoneResendsVoice(_ index: Int) {
        guard reachable, !phoneDead, let chunk = script.parts.first(where: { $0.audioChunk != nil && $0.audioChunkIndex == index }),
              phone.turnId == chunk.id else { return }
        watchReceive(phone.stamp(chunk, at: now).chunk)
    }

    private mutating func relaunchPhone() {
        phone = phoneKept.map { ReplyLedger(restoring: $0, at: now) } ?? ReplyLedger()
        phoneDead = true
    }

    // MARK: Watch

    private mutating func goAway() { running = false }

    private mutating func comeBack() {
        running = true
        // The app runs again: its first tick sees the gap and resumes the turn; the link's return asks for parts.
        watchResumed(gap: now - watch.lastTick > WatchTickGap.suspended)
    }

    private mutating func watchResumed(gap: Bool) {
        if gap { watch.talk.handle(.linkResumed, now: now) }
        if now - watch.lastTick >= ReplyLedger.voiceServeWithin { watch.voice.silenceBuffered() }  // held too long to play
        watch.lastTick = now
        if !scenario.userInfoLast { deliverUserInfo() }
        if gap || linkUp, let ask = watch.receiver.resumed(at: now) { phoneGot(ask) }
        if scenario.userInfoLast { deliverUserInfo() }
    }

    private mutating func deliverUserInfo() {
        let queued = userInfo
        userInfo = []
        for chunk in queued { watchReceive(chunk) }
    }

    private mutating func relaunchWatch() {
        running = false
        watch = WatchApp()  // everything in memory is gone; the open turn is on disk
    }

    private mutating func relaunchedWatchRuns() {
        running = true
        watch.lastTick = now
        if let turn = openTurnOnDisk, let ask = watch.receiver.reopen(turn, at: now) {
            watch.talk.handle(.reopened, now: now)
            phoneGot(ask)
        }
        deliverUserInfo()
    }

    private mutating func advance(to t: TimeInterval) {
        guard running else { now = max(now, t); return }  // suspended: no ticks
        while watch.lastTick + 0.5 <= t {
            watch.lastTick += 0.5
            now = watch.lastTick
            tick()
        }
        now = max(now, t)
    }

    private mutating func tick() {
        // transferUserInfo reaches a Watch app that runs with the link up (how soon on a real Watch: not measured).
        if reachable, !userInfo.isEmpty, !scenario.userInfoLast { deliverUserInfo() }
        watch.talk.handle(.tick, now: now)
        if watch.talk.state == .failed(.tooSlow) { result.saidTooLong = true }
        apply(watch.receiver.tick(at: now), chunk: nil)
        if let step = watch.voice.tick(at: now) { playVoice(step) }
        if watch.talk.audioStalled(at: now) { watch.talk.handle(.audioFinished, now: now) }
        finishIfDone()
    }

    private mutating func watchReceive(_ chunk: TalkReplyChunk) {
        guard running else { return }
        let step = watch.receiver.receive(chunk, at: now)
        if chunk.wholeText, !step.otherTurn, !step.duplicate { result.wholeTextCame = true }
        apply(step, chunk: chunk)
    }

    private mutating func watchGone(_ id: String) {
        apply(watch.receiver.phoneGone(id: id, at: now), chunk: nil)
    }

    /// What WatchViewModel does with a receiver step.
    private mutating func apply(_ step: ReplyReceiver.Step, chunk: TalkReplyChunk?) {
        openTurnOnDisk = watch.receiver.openTurn
        defer {
            // 40-1: the card is the reply's, and shows as soon as its care has come and any of her text shows.
            if !step.otherTurn, let care = watch.receiver.care, !watch.shown.isEmpty { watch.card = care }
            noteMoment()
        }
        guard !step.otherTurn, !step.duplicate else { return }
        if step.nothingKept {
            watch.talk.handle(.nothingKept, now: now)
            return
        }
        // The end of a stopped turn (WatchViewModel's "interrupted" branch): what text came is kept, Talk is ready.
        if let chunk, chunk.error == "interrupted", chunk.textIsFinal, watch.textFinals == 0 {
            watch.shown += step.textDelta
            watch.textFinals += 1
            watch.card = watch.receiver.care
            watch.talk.handle(.replyCancelled, now: now)
            result.stopEnded = true
            if let confirm = step.confirm { phoneGot(confirm) }
            if let next = StopEnding.talkInput(after: chunk) { result.stopInputs.append(next) }  // 38-9, once
            return
        }
        if let replaced = step.textReplaced { watch.shown = replaced }
        if !step.textDelta.isEmpty {
            watch.shown += step.textDelta
            if !step.textNowFinal { watch.talk.handle(.replyProgress, now: now) }
        }
        if let chunk, step.take, let audio = chunk.audioChunk {
            let data = watch.receiver.playsVoice(of: chunk) ? audio : Data()
            watch.voice.receive(index: chunk.audioChunkIndex, data: data, isFinal: chunk.audioIsFinal,
                                total: chunk.audioTotalChunks, at: now)
            playVoice(watch.voice.drain(at: now))
        }
        if let end = step.endWithText {
            if step.textNowFinal { watch.textFinals += 1 }
            watch.card = watch.receiver.care
            watch.shown = end
            watch.talk.handle(.wholeTextShown(text: end), now: now)
        } else if step.textNowFinal {
            watch.textFinals += 1
            watch.card = watch.receiver.care
            watch.talk.handle(.reply(text: watch.shown, hasAudio: watch.voice.hasAudio || step.textReplaced != nil, fallback: false),
                              now: now)
        }
        if watch.textFinals > 1 { result.textShownTwice += 1 }
        if let ask = step.ask { phoneGot(ask) }
        if let confirm = step.confirm { phoneGot(confirm) }
        finishIfDone()
    }

    /// 40-1: one moment of the screen. Text of a flagged turn shows with no card beside it (only the old stream,
    /// care on the last part alone, may do that before its last part came).
    private mutating func noteMoment() {
        result.moments += 1
        if !watch.shown.isEmpty, watch.card == nil, script.care != nil, !script.careOnlyLast { result.textWithoutCard += 1 }
    }

    private mutating func playVoice(_ step: ReplyVoiceQueue.Step) {
        watch.receiver.voicePlayed(through: watch.voice.playedThrough)
        openTurnOnDisk = watch.receiver.openTurn
        for data in step.play where !data.isEmpty {
            let index = Int(data[0])
            if result.voicePlayed.contains(index) { result.spokenTwice += 1 }
            result.voicePlayed.append(index)
            if now - (stampedAt[index] ?? now) > ReplyLedger.voiceMaxAge { result.staleVoice += 1 }
        }
        if step.play.contains(where: { !$0.isEmpty }) { watch.talk.handle(.audioPlaying(playsUntil: step.playsUntil), now: now) }
        for index in step.ask { phoneResendsVoice(index) }
    }

    /// The player's end: every voice that will come has played (VoicePlayer.onFinished), or no voice is coming.
    private mutating func finishIfDone() {
        guard !watch.finishedVoice, case .speaking = watch.talk.state, watch.receiver.settled else { return }
        let voiceDone = !watch.voice.hasAudio || (watch.voice.isFinished && now >= watch.voice.playsUntil)
        guard voiceDone else { return }
        watch.finishedVoice = true
        watch.talk.handle(.audioFinished, now: now)
    }
}
