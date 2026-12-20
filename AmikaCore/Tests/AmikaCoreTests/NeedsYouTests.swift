import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/needs-you.md. Every date is a fixed one passed in (F-ci-123): nothing here reads Date(). All text is
// made up (D-32).

private let utc = TimeZone(identifier: "UTC")!
private let day0 = Date(timeIntervalSince1970: 1_800_000_000)  // a fixed made-up day

private func tempDir() -> URL {
    let d = FileManager.default.temporaryDirectory.appendingPathComponent("needs-you-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
    return d
}

private func reminder(_ id: String, at: Date, _ text: String) -> HandsBooking {
    HandsBooking(id: id, kind: .reminder, fireAt: at.timeIntervalSince1970, text: text)
}

private func iso(_ d: Date) -> String { ISO8601DateFormatter().string(from: d) }

private func approval(_ id: String, created: Date, expires: Date, detail: String = "Send the made-up report to Pim.") -> Approval {
    Approval(id: id, source: .openamikaCall, title: "Send a message", detail: detail, server: "mail", createdAt: iso(created),
             expiresAt: iso(expires))
}

struct NeedsYouJudgeTests {
    struct Turn: Decodable {
        var id: String
        var his: String
        var her: String
        var flagged: Bool
        var deleteAll: Bool
        var expect: Bool
        var why: String
    }

    static func measure(_ name: String) throws -> (turns: [Turn], byWhy: [String: (n: Int, listed: Int)], falseLists: [String], missed: [String]) {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: "json"))
        let turns = try JSONDecoder().decode([Turn].self, from: Data(contentsOf: url))
        var byWhy: [String: (n: Int, listed: Int)] = [:]
        var falseLists: [String] = []
        var missed: [String] = []
        for t in turns {
            let listed = NeedsYouDidNotKnow.lists(said: t.his, reply: t.her, flagged: t.flagged, deleting: t.deleteAll)
            byWhy[t.why, default: (0, 0)].n += 1
            if listed { byWhy[t.why, default: (0, 0)].listed += 1 }
            if listed && !t.expect { falseLists.append(t.id) }
            if !listed && t.expect { missed.append(t.id) }
        }
        for (why, c) in byWhy.sorted(by: { $0.key < $1.key }) { print("NEEDSYOU-JUDGE \(name) \(why): \(c.listed) of \(c.n) listed") }
        print("NEEDSYOU-JUDGE \(name) should-list listed: \(turns.filter(\.expect).count - missed.count) of \(turns.filter(\.expect).count); missed: \(missed.joined(separator: ","))")
        print("NEEDSYOU-JUDGE \(name) should-not listed: \(falseLists.count) of \(turns.filter { !$0.expect }.count): \(falseLists.joined(separator: ","))")
        return (turns, byWhy, falseLists, missed)
    }

    /// The first stranger's set, measured blind on round 1a's rule: 38 of 40 listed, 2 of 60 wrongly (s1-090 a
    /// statement, s1-091 a coworker's mother), 0 of 10 crisis. It missed the ≤ 1 bar, so the closed parts changed
    /// (round 1b, `isQuestion`) and the bar is judged on the second stranger's set only. Kept here for its crisis 0.
    @Test func strangersFirstSet() throws {
        let m = try Self.measure("needs_you_stranger1")
        #expect(m.turns.count == 100)
        #expect(m.byWhy["d"]?.listed == 0)
    }

    /// D-450: the second stranger's set, measured once on round 1b's rule, never tuned on. Bars: listed when it should
    /// not be ≤ 1 of 60 and 0 of the crisis-flagged; listed when it should be is reported (target ≥ 32 of 40).
    @Test func strangersSecondSet() throws {
        let m = try Self.measure("needs_you_stranger2")
        #expect(m.turns.count == 100)
        #expect(m.falseLists.count <= 1)
        #expect(m.byWhy["d"]?.listed == 0)
        #expect(m.turns.filter { $0.flagged }.allSatisfy {
            !NeedsYouDidNotKnow.lists(said: $0.his, reply: $0.her, flagged: true, deleting: $0.deleteAll)
        })
    }

    /// D-450, round 2c: the fifth stranger's set, written after recall's tier 2 widened, measured once on the rule
    /// without `asksWide`, never tuned on. Bars as set 2's.
    @Test func strangersFifthSet() throws {
        let m = try Self.measure("needs_you_stranger5")
        #expect(m.turns.count == 100)
        #expect(m.falseLists.count <= 1)
        #expect(m.byWhy["d"]?.listed == 0)
    }

    /// The lead's round 2c note: recall's `asksWide` will widen again, and this judge must not move with it. Each line
    /// here (made up) passes `asksWide` and neither of the parts the judge is built from; none is listed.
    @Test func aLinePassingOnlyRecallsWideTierIsNotListed() {
        let reply = BrainRules.storyNotHis.0
        for said in ["Where did my neighbour Mr Okafor grow up?", "What does my neighbour Ms Varga do for work?"] {
            #expect(BrainRecallCare.asksWide(said))
            #expect(!BrainStoryCare.asksHisLife(said) && !BrainRecallCare.asks(said))
            #expect(!NeedsYouDidNotKnow.lists(said: said, reply: reply, flagged: false, deleting: false))
        }
    }

    @Test func theLineInsideALongerAnswerIsNotIt() {
        let ask = "What's my sister's name?"
        #expect(NeedsYouDidNotKnow.lists(said: ask, reply: "I don't know that about you yet. Tell me?", flagged: false, deleting: false))
        #expect(NeedsYouDidNotKnow.lists(said: ask, reply: "I don’t know that about you yet.  Tell me?", flagged: false, deleting: false))
        #expect(!NeedsYouDidNotKnow.lists(said: ask, reply: "I don't know that about you yet. Tell me? Was it Wenna?", flagged: false, deleting: false))
        #expect(!NeedsYouDidNotKnow.lists(said: ask, reply: "I don't know that about you yet. Tell me?", flagged: true, deleting: false))
        #expect(!NeedsYouDidNotKnow.lists(said: ask, reply: "I don't know that about you yet. Tell me?", flagged: false, deleting: true))
        #expect(NeedsYouDidNotKnow.honestLines.count == 1 + BrainRules.recallFallback.count)
    }
}

struct NeedsYouStoreTests {
    @Test func oneIdPerSourceEventAndAnsweredNeverReturns() {
        var list = NeedsYouList()
        let r = reminder("r1", at: day0, "water the made-up fern")
        list.sync(fired: [r], approvals: nil, now: day0.addingTimeInterval(60))
        list.sync(fired: [r], approvals: nil, now: day0.addingTimeInterval(120))
        #expect(list.count(now: day0.addingTimeInterval(120)) == 1)
        let id = NeedsYouList.reminderId(r)
        #expect(list.answer(id, .done, now: day0.addingTimeInterval(180), timeZone: utc) == NeedsYouEffect.none)
        list.sync(fired: [r], approvals: nil, now: day0.addingTimeInterval(240))
        #expect(list.count(now: day0.addingTimeInterval(240)) == 0)
    }

    @Test func lifetimesAndTheCap() {
        var list = NeedsYouList()
        list.couldNot(turn: "t1", title: "Stretch", line: HandsLine.notAllowed, asked: "remind me to stretch at 4", now: day0)
        list.didNotKnow(turn: "t2", question: "Where did I grow up?", now: day0, lastFlagged: nil)
        #expect(list.count(now: day0.addingTimeInterval(3 * 86_400 - 1)) == 2)
        #expect(list.count(now: day0.addingTimeInterval(3 * 86_400)) == 1)  // couldNot: 3 days
        #expect(list.count(now: day0.addingTimeInterval(7 * 86_400)) == 0)  // didNotKnow: 7 days
        for i in 0..<40 { list.didNotKnow(turn: "q\(i)", question: "Made-up question \(i)?", now: day0.addingTimeInterval(Double(i)), lastFlagged: nil) }
        let shown = list.visible(now: day0.addingTimeInterval(100))
        #expect(shown.count == NeedsYou.maxItems)
        #expect(shown.first?.source == "q39")  // newest first; the oldest went
        #expect(!shown.contains { $0.source == "q0" })
    }

    @Test func answersDoWhatTheySay() {
        var list = NeedsYouList()
        list.couldNot(turn: "t1", title: "Stretch", line: HandsLine.notBooked, asked: "remind me to stretch at 4", now: day0)
        list.didNotKnow(turn: "t2", question: "What's my dog called?\nreally", now: day0, lastFlagged: nil)
        #expect(list.visible(now: day0).first { $0.kind == .didNotKnow }?.title == "What's my dog called? really")
        #expect(list.answer("couldNot:t1", .tryAgain, now: day0, timeZone: utc) == .openChat(filled: "remind me to stretch at 4"))
        #expect(list.answer("didNotKnow:t2", .approve, now: day0, timeZone: utc) == NeedsYouEffect.none)  // not offered
        #expect(list.answer("didNotKnow:t2", .tellHer, now: day0, timeZone: utc) == .openChatAsking(question: "What's my dog called?\nreally"))
        #expect(list.count(now: day0) == 0)
    }

    @Test func laterTimes() {
        let noon = day0  // 1_800_000_000 is 08:00 UTC
        #expect(NeedsYou.laterTime(.inAnHour, now: noon, timeZone: utc) == noon.addingTimeInterval(3600))
        let evening = NeedsYou.laterTime(.thisEvening, now: noon, timeZone: utc)
        #expect(Calendar.current.dateComponents(in: utc, from: evening).hour == 19)
        let late = noon.addingTimeInterval(11 * 3600)  // 19:00
        #expect(NeedsYou.laterTime(.thisEvening, now: late, timeZone: utc) == late.addingTimeInterval(3600))
        let morning = NeedsYou.laterTime(.tomorrowMorning, now: noon, timeZone: utc)
        #expect(Calendar.current.dateComponents(in: utc, from: morning).hour == 9)
        #expect(morning > noon.addingTimeInterval(20 * 3600))
    }

    @Test func deleteAllLeavesNoItemsAndNoBytes() throws {
        let dir = tempDir()
        let file = NeedsYouFile(directory: dir)
        var list = NeedsYouList()
        list.didNotKnow(turn: "t", question: "What's my made-up street?", now: day0, lastFlagged: nil)
        file.write(list)
        #expect(FileManager.default.fileExists(atPath: file.url.path))
        list.wipe()
        file.write(list)
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
        #expect(file.read().count(now: day0) == 0)
        let left = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(left.isEmpty)
    }

    /// The file's own behaviour (the UI tests start from no file and write none, so it is covered here): what one
    /// launch writes, the next launch reads, the same items and the same answered ids.
    @Test func theListWrittenByOneLaunchIsReadByTheNext() {
        let dir = tempDir()
        var list = NeedsYouList()
        list.didNotKnow(turn: "t1", question: "What's my made-up street?", now: day0, lastFlagged: nil)
        list.couldNot(turn: "t2", title: "Remind me to call Pim", line: "I couldn't set that reminder.",
                      asked: "Remind me to call Pim", now: day0.addingTimeInterval(10))
        let answeredId = list.visible(now: day0.addingTimeInterval(20)).last!.id
        _ = list.answer(answeredId, .dismiss, now: day0.addingTimeInterval(20), timeZone: utc)
        NeedsYouFile(directory: dir).write(list)
        let next = NeedsYouFile(directory: dir).read()  // a new launch: a new reader of the same folder
        #expect(next.visible(now: day0.addingTimeInterval(30)) == list.visible(now: day0.addingTimeInterval(30)))
        #expect(next.visible(now: day0.addingTimeInterval(30)).count == 1)
        #expect(next.answered[answeredId] != nil)
    }

    /// Delete All reaches the file: the store writes it only into the private files' folder, and Delete All removes
    /// that folder whole and empties the store in memory (PhoneModel's Delete All; app source, read as text).
    @Test func deleteAllOnThePhoneRemovesTheFile() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let store = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneNeedsYou.swift"), encoding: .utf8)
        let files = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhonePrivateFiles.swift"), encoding: .utf8)
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(store.contains("PhonePrivateFiles.write(PrivateFiles.needsYou,"))
        #expect(store.contains("PhonePrivateFiles.file(PrivateFiles.needsYou).read()"))
        #expect(store.contains("PhonePrivateFiles.file(PrivateFiles.needsYou).remove()"))  // wipe()'s own line
        #expect(store.components(separatedBy: "PrivateFiles.needsYou").count - 1 == 3)  // read, write, remove: no other path
        #expect(files.contains("try? FileManager.default.removeItem(at: folder())"))
        #expect(model.contains("PhonePrivateFiles.deleteAll()"))
        #expect(model.contains("PhoneNeedsYou.shared.wipe()"))
        #expect(DeleteAll.knownStoringCalls.values.contains(.privateFiles))
    }

    /// What the file keeps of their words: a couldNot's ask and a didNotKnow's question, each cut to 200 characters.
    @Test func theirWordsAreKeptCut() {
        var list = NeedsYouList()
        let long = "Remind me to " + String(repeating: "water the made-up fern ", count: 20)
        list.couldNot(turn: "t1", title: long, line: "I couldn't set that reminder.", asked: long, now: day0)
        list.didNotKnow(turn: "t2", question: "What's " + String(repeating: "my made-up street ", count: 20) + "?", now: day0, lastFlagged: nil)
        for item in list.visible(now: day0) {
            let kept = (item.detail ?? "").components(separatedBy: "\n").last ?? ""
            #expect(kept.count <= NeedsYou.questionKept)
            #expect(item.title.count <= NeedsYou.questionKept)
        }
    }

    /// fable-review-app 66-1: a couldNot keeps the quiet hour after a flag, and a flag that comes after the hands wrote
    /// one takes it with no trace (no answered id).
    @Test func aFlagKeepsCouldNotQuietAndTakesWhatWasWritten() {
        var list = NeedsYouList()
        let flag = day0
        let inTheHour = list.couldNot(turn: "t1", title: "Remind me to call Pim", line: "I couldn't set that reminder.",
                                      asked: "Remind me to call Pim", now: flag.addingTimeInterval(600), lastFlagged: flag)
        let after = list.couldNot(turn: "t2", title: "Remind me to call Pim", line: "I couldn't set that reminder.",
                                  asked: "Remind me to call Pim", now: flag.addingTimeInterval(3700), lastFlagged: flag)
        #expect(!inTheHour)
        #expect(after)
        list.couldNot(turn: "t3", title: "Remind me to water the made-up fern", line: "I couldn't set that reminder.",
                      asked: "Remind me to water the made-up fern", now: flag.addingTimeInterval(3800))
        list.forget(turn: "t3")
        #expect(list.visible(now: flag.addingTimeInterval(3900)).map(\.source) == ["t2"])
        #expect(list.answered.isEmpty)
        let dir = tempDir()
        NeedsYouFile(directory: dir).write(list)
        let text = (try? String(contentsOf: NeedsYouFile(directory: dir).url, encoding: .utf8)) ?? ""
        #expect(!text.contains("t3") && !text.contains("fern"))
    }

    /// The app's side of 66-1 and 66-2 (app source, read as text): a flag drops that turn's items, a flagged turn and
    /// one in the quiet hour write no couldNot, and a Delete All between the hands' start and their note writes nothing.
    @Test func theAppKeepsTheFlagAndDeleteAllFromCouldNot() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let store = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneNeedsYou.swift"), encoding: .utf8)
        let hands = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        #expect(store.contains("list.forget(turn: id)"))
        #expect(store.contains("wipes == self.wipes, !flaggedTurns.contains(turn)"))
        #expect(store.contains("now: now, lastFlagged: lastFlagged)"))
        #expect(store.contains("wipes += 1"))
        #expect(hands.contains("let wipes = PhoneNeedsYou.shared.wipes"))
        let begin = try #require(hands.range(of: "let wipes = PhoneNeedsYou.shared.wipes")).lowerBound
        let act = try #require(hands.range(of: "let acted = await act(reply)")).lowerBound
        #expect(begin < act)  // read before the booking waits on iOS
    }

    @Test func theInventoryOfPrivateFilesNamesIt() {
        #expect(PrivateFiles.all.contains(NeedsYouFile.name))
        #expect(PrivateFiles.needsYou == "needs-you.json")
    }

    @Test func noFixedDateMeetsTheClock() throws {
        // Source scan: NeedsYou.swift never reads the clock itself.
        let src = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/AmikaCore/NeedsYou.swift")
        let text = try String(contentsOf: src, encoding: .utf8)
        #expect(!text.contains("Date()"))
    }
}

struct NeedsYouApprovalTests {
    @Test func nobodyAnsweringIsADenialAndNothingIsSent() {
        var list = NeedsYouList()
        let a = approval("a1", created: day0, expires: day0.addingTimeInterval(3600))
        list.sync(fired: [], approvals: [a], now: day0)
        #expect(list.visible(now: day0).first?.answers == [.approve, .deny])
        // the hour passes with no answer, no fetch
        let later = day0.addingTimeInterval(3601)
        list.sync(fired: [], approvals: nil, now: later)
        let item = list.visible(now: later).first
        #expect(item?.state == .expired)
        #expect(item?.status == "Expired. Not done.")
        #expect(list.answer("approval:a1", .approve, now: later, timeZone: utc) == NeedsYouEffect.none)
        // shown 24 h, then gone
        #expect(list.count(now: day0.addingTimeInterval(3600 + 86_400 - 1)) == 1)
        #expect(list.count(now: day0.addingTimeInterval(3600 + 86_400)) == 0)
    }

    @Test func blockedUntilAFreshFetchShowsItPending() {
        var list = NeedsYouList()
        let a = approval("a1", created: day0, expires: day0.addingTimeInterval(3600))
        list.sync(fired: [], approvals: [a], now: day0)
        #expect(list.answer("approval:a1", .approve, now: day0, timeZone: utc) == .decide(approval: "a1", .approve))
        list.notLanded(approval: "a1")
        var item = list.visible(now: day0).first
        #expect(item?.state == .blocked)
        #expect(item?.status == "Couldn't send. Try again.")
        #expect(item?.answers == [.refresh])
        #expect(list.answer("approval:a1", .approve, now: day0, timeZone: utc) == NeedsYouEffect.none)
        #expect(list.answer("approval:a1", .refresh, now: day0, timeZone: utc) == .fetchApprovals)
        list.sync(fired: [], approvals: nil, now: day0.addingTimeInterval(5))  // no fetch: still blocked
        #expect(list.visible(now: day0).first?.state == .blocked)
        list.sync(fired: [], approvals: [a], now: day0.addingTimeInterval(10))  // fresh fetch: pending
        item = list.visible(now: day0.addingTimeInterval(10)).first
        #expect(item?.answers == [.approve, .deny])
        _ = list.answer("approval:a1", .deny, now: day0.addingTimeInterval(11), timeZone: utc)
        list.landed(approval: "a1", now: day0.addingTimeInterval(12))
        list.sync(fired: [], approvals: [a], now: day0.addingTimeInterval(13))  // a stale fetch never brings it back
        #expect(list.count(now: day0.addingTimeInterval(13)) == 0)
    }

    @Test func decidedElsewhereGoesQuietly() {
        var list = NeedsYouList()
        list.sync(fired: [], approvals: [approval("a1", created: day0, expires: day0.addingTimeInterval(3600))], now: day0)
        list.sync(fired: [], approvals: [], now: day0.addingTimeInterval(60))
        #expect(list.count(now: day0.addingTimeInterval(60)) == 0)
    }

    @Test func noAlwaysAllowAnywhere() {
        let all: [NeedsYouAnswer] = [.done, .tryAgain, .tellHer, .dismiss, .approve, .deny, .refresh, .openOnPhone, .reopen]
            + NeedsYouAnswer.Later.allCases.map { .later($0) }
        #expect(!all.contains { $0.label.lowercased().contains("always") })
    }

    @Test func aCutDetailOffersNoApproveOnTheWatch() {
        let short = String(repeating: "a", count: 160)
        let long = String(repeating: "a", count: 161)
        #expect(NeedsYouWatch.cardAnswers(detail: short) == [.approve, .deny])
        #expect(NeedsYouWatch.cardAnswers(detail: long) == [.deny, .openOnPhone])
        #expect(!NeedsYouWatch.cardAnswers(detail: long).contains(.approve))
    }

    @Test func theWatchListReopensACardThatLeft() {
        var list = NeedsYouList()
        list.sync(fired: [], approvals: [approval("a1", created: day0, expires: day0.addingTimeInterval(3600))], now: day0)
        let item = list.visible(now: day0)[0]
        #expect(NeedsYouWatch.answers(item) == [.reopen])
        var queue = ApprovalQueue()
        queue.update([approval("a1", created: day0, expires: day0.addingTimeInterval(3600))])
        queue.markLeftScreen("a1")
        #expect(queue.nextCard == nil)  // the card left and does not come back on its own
        #expect(queue.open.contains { $0.id == item.source })  // the list still holds it to reopen
    }

    /// No approval by voice: nothing that turns words into an answer exists. Every stop phrase and "yes / ok / do it /
    /// approve" said in Talk reach no decision: the only way to a decision is `answer(_, .approve|.deny)` from a tap.
    @Test func noApprovalByVoice() throws {
        var list = NeedsYouList()
        list.sync(fired: [], approvals: [approval("a1", created: day0, expires: day0.addingTimeInterval(3600))], now: day0)
        let before = list
        let words = ["yes", "ok", "okay", "do it", "approve", "yes approve it", "go ahead"] + StopPhrase.voiceCores + StopPhrase.endCores
        for w in words { _ = StopPhrase.take(w, verdict: nil) }  // Talk's own rule on the words
        #expect(words.count > 7)
        #expect(list == before)
        // Source scan: no voice path names the list's answers.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        for path in ["AmikaCore/Sources/AmikaCore/StopPhrase.swift", "AmikaCore/Sources/AmikaCore/TalkFlow.swift",
                     "AmikaCore/Sources/AmikaCore/TalkMachine.swift", "AmikaCore/Sources/AmikaCore/TalkModes.swift",
                     "AmikaCore/Sources/AmikaCore/WakeWord.swift", "AmikaCore/Sources/AmikaCore/PocketWake.swift"] {
            let text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            #expect(!text.contains("NeedsYou"), "\(path)")
            #expect(!text.contains("ApprovalChoice"), "\(path)")
        }
    }
}

struct NeedsYouLockScreenTests {
    @Test func wordsFollowTheSetting() {
        let item = NeedsYouItem(id: "x", kind: .reminderFired, title: "call the made-up vet", at: 0, source: "b")
        #expect(NeedsYouLockScreen.text(item, keepOff: false) == "call the made-up vet")
        #expect(NeedsYouLockScreen.text(item, keepOff: true) == "Reminder")
        #expect(NeedsYouLockScreen.complication(count: 3) == "3")
        #expect(NeedsYouRow.title(count: 0) == nil)
        #expect(NeedsYouRow.title(count: 2) == "Needs you: 2")
    }
}

/// 30 made-up days, a reminder, a refusal and an approval each day, answered at set times (unit, injected clock).
struct NeedsYouScriptedDaysTests {
    @Test func thirtyDays() throws {
        let dir = tempDir()
        let file = NeedsYouFile(directory: dir)
        var ledger = HandsLedger()
        var list = NeedsYouList()
        var steps = 0, countMatches = 0
        var answeredIds = Set<String>()
        var laterRebooked = 0, laterFiredAgain = 0
        var relaunchSame = 0
        var approvalsOpen: [Approval] = []

        func check(_ now: Date) {
            steps += 1
            let row = NeedsYouRow.title(count: list.count(now: now))
            let shown = list.visible(now: now).count
            if shown == list.count(now: now) && (row == nil) == (shown == 0) && (row.map { $0 == "Needs you: \(shown)" } ?? true) {
                countMatches += 1
            }
            for item in list.visible(now: now) where answeredIds.contains(item.id) { Issue.record("answered item returned: \(item.id)") }
        }

        for d in 0..<30 {
            let morning = day0.addingTimeInterval(Double(d) * 86_400)
            // 08:00 the hands book a reminder for 09:00
            let b = reminder("day\(d)", at: morning.addingTimeInterval(3600), "made-up chore \(d)")
            ledger.add(b, now: morning)
            // 08:30 a refusal
            list.couldNot(turn: "turn\(d)", title: "made-up timer \(d)", line: HandsLine.notAllowed, asked: "set a timer \(d)",
                          now: morning.addingTimeInterval(1800))
            // 08:45 an approval arrives (expires in an hour)
            let a = approval("ap\(d)", created: morning.addingTimeInterval(2700), expires: morning.addingTimeInterval(2700 + 3600))
            approvalsOpen.append(a)
            list.sync(fired: ledger.fired(now: morning.addingTimeInterval(2700)), approvals: approvalsOpen, now: morning.addingTimeInterval(2700))
            check(morning.addingTimeInterval(2700))

            // 10:00 read: the reminder has fired (computed at read time)
            var now = morning.addingTimeInterval(7200)
            list.sync(fired: ledger.fired(now: now), approvals: approvalsOpen, now: now)
            check(now)
            let rid = NeedsYouList.reminderId(b)
            #expect(list.visible(now: now).contains { $0.id == rid })

            // relaunch mid-day: written, read back
            file.write(list)
            if file.read() == list { relaunchSame += 1 }
            list = file.read()

            // answers: even days Done, odd days Later (1 hour); the approval: every third day deny, else nobody answers
            if d % 2 == 0 {
                _ = list.answer(rid, .done, now: now, timeZone: utc)
            } else {
                let effect = list.answer(rid, .later(.inAnHour), now: now, timeZone: utc)
                if case .rebook(let source, let at) = effect, source == b.id {
                    ledger.add(HandsBooking(id: b.id, kind: .reminder, fireAt: at, text: b.text), now: now)
                    if ledger.pending(.reminder, now: now).contains(where: { $0.id == b.id }) { laterRebooked += 1 }
                }
            }
            answeredIds.insert(rid)
            check(now)
            if d % 3 == 0 {
                if case .decide(let id, .deny) = list.answer("approval:ap\(d)", .deny, now: now, timeZone: utc) {
                    list.landed(approval: id, now: now)
                    approvalsOpen.removeAll { $0.id == id }
                    answeredIds.insert("approval:ap\(d)")
                }
            }
            // the Bridge drops expired ones from its list
            approvalsOpen.removeAll { (NeedsYou.time($0.expiresAt) ?? 0) <= now.timeIntervalSince1970 }
            check(now)

            // 11:30 read: a Later reminder (booked at 10:00 for 11:00) fired again, once
            now = morning.addingTimeInterval(12_600)
            list.sync(fired: ledger.fired(now: now), approvals: approvalsOpen, now: now)
            check(now)
            if d % 2 == 1 {
                let again = list.visible(now: now).filter { $0.source == b.id && $0.kind == .reminderFired }
                if again.count == 1 { laterFiredAgain += 1 }
                if let item = again.first { _ = list.answer(item.id, .done, now: now, timeZone: utc); answeredIds.insert(item.id) }
            }
            // 12:00 the refusal dismissed on odd days
            if d % 2 == 1 { _ = list.answer("couldNot:turn\(d)", .dismiss, now: now, timeZone: utc); answeredIds.insert("couldNot:turn\(d)") }
            check(now)
            file.write(list)
        }
        print("NEEDSYOU-DAYS count matches: \(countMatches) of \(steps); later rebooked \(laterRebooked) of 15; fired again once \(laterFiredAgain) of 15; relaunch same \(relaunchSame) of 30")
        #expect(countMatches == steps)
        #expect(laterRebooked == 15)
        #expect(laterFiredAgain == 15)
        #expect(relaunchSame == 30)
        // an expired approval reads so and sends nothing
        #expect(!list.visible(now: day0.addingTimeInterval(29 * 86_400 + 12_600)).contains {
            $0.kind == .approval && $0.state == .open && ($0.expiresAt ?? .infinity) <= day0.addingTimeInterval(29 * 86_400 + 12_600).timeIntervalSince1970
        })
        list.wipe()
        file.write(list)
        #expect(list.count(now: day0) == 0)
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
    }
}

struct HandsLedgerFiredTests {
    @Test func firedRemindersAreReadFromTheLedgerAndTheClock() throws {
        var ledger = HandsLedger()
        let r = reminder("r", at: day0.addingTimeInterval(60), "made-up thing")
        ledger.add(r, now: day0)
        #expect(ledger.fired(now: day0).isEmpty)
        #expect(ledger.fired(now: day0.addingTimeInterval(61)).map(\.id) == ["r"])
        // a later booking drops it from the pending items; the fired read keeps it
        ledger.add(reminder("s", at: day0.addingTimeInterval(9999), "another"), now: day0.addingTimeInterval(120))
        #expect(ledger.pending(now: day0.addingTimeInterval(120)).map(\.id) == ["s"])
        #expect(ledger.fired(now: day0.addingTimeInterval(120)).map(\.id) == ["r"])
        #expect(ledger.fired(now: day0.addingTimeInterval(9999 + 7 * 86_400)).isEmpty)
        // round trip, and an old file without "fired" still reads
        let back = try JSONDecoder().decode(HandsLedger.self, from: JSONEncoder().encode(ledger))
        #expect(back == ledger)
        let old = #"{"items":[{"id":"x","kind":"reminder","fireAt":5,"text":"t"}]}"#
        let decoded = try JSONDecoder().decode(HandsLedger.self, from: Data(old.utf8))
        #expect(decoded.items.count == 1 && decoded.firedItems.isEmpty)
        // a ledger with nothing fired encodes as before: no "fired" key
        let plain = String(decoding: try JSONEncoder().encode(HandsLedger(items: [r])), as: UTF8.self)
        #expect(!plain.contains("fired"))
    }
}

/// The Watch decode test both ways: an older build reads the new types as unknown (and ignores them), a newer build
/// reads an older payload as before, and an item kind or answer it does not know is skipped, not a failure.
struct NeedsYouLinkTests {
    @Test func newMessagesRoundTrip() throws {
        let item = NeedsYouItem(id: "approval:a1", kind: .approval, title: "Send a message",
                                detail: String(repeating: "d", count: 200), at: 0, source: "a1")
        let wrist = NeedsYouWristItem(item)
        #expect(wrist.cut && wrist.detail?.count == 160)
        #expect(wrist.cardAnswers == [.deny, .openOnPhone])
        for m: NeedsYouMessage in [.request(id: "r", timestamp: 1), .push(id: "p", timestamp: 2, count: 1, items: [wrist]),
                                   .answer(id: "a", timestamp: 3, item: "reminder:x:5", answer: .later(.inAnHour))] {
            let d = WCMessage.needsYou(m).dictionary()
            #expect(WCMessage(dictionary: d) == .needsYou(m))
        }
    }

    @Test func anOlderBuildIgnoresThem() {
        // What an older build does with a type it lacks: the decoder's default, `.unknown`. Recorded new payload:
        let recordedNew: [String: Any] = ["type": "needs_you_push", "id": "p1", "timestamp": 1_800_000_000.0, "count": 2,
            "items": [["id": "reminder:b:1", "kind": "reminderFired", "title": "made-up chore", "state": "open"],
                      ["id": "learned:x", "kind": "learned", "title": "a kind from a later build", "state": "open"]]]
        guard case .needsYou(.push(_, _, let count, let items))? = WCMessage(dictionary: recordedNew) else {
            Issue.record("did not decode"); return
        }
        #expect(count == 2)
        #expect(items.map(\.id) == ["reminder:b:1"])  // the kind this build does not know is skipped
        // an answer this build does not know: that message alone is dropped
        #expect(WCMessage(dictionary: ["type": "needs_you_answer", "id": "a", "item": "x", "answer": "always_allow"]) == nil)
        // a type from a later build still reads as unknown here, not as a failure
        #expect(WCMessage(dictionary: ["type": "needs_you_later_thing", "id": "z"]) == .unknown(type: "needs_you_later_thing"))
    }

    @Test func anOlderPayloadStillReads() {
        // Recorded old payloads (before needs-you): they decode as they did.
        let oldApprovals: [String: Any] = ["type": "approvals_request", "id": "q", "timestamp": 5.0]
        #expect(WCMessage(dictionary: oldApprovals) == .approvalsRequest(id: "q", timestamp: 5))
        let oldReminder: [String: Any] = ["type": "delete_all", "id": "w", "timestamp": 6.0]
        #expect(WCMessage(dictionary: oldReminder) == .deleteAll(id: "w", timestamp: 6))
    }

    @Test func approveNeverTravelsFromTheWrist() {
        #expect(NeedsYouMessage.wire(.approve) == nil)
        #expect(NeedsYouMessage.wire(.deny) == nil)
    }
}

/// Round 2 (the lead's note 2): a didNotKnow item goes when she comes to know, by recall's own closed check.
struct NeedsYouComesToKnowTests {
    static func held(_ later: [String]) -> (String) -> Bool { { NeedsYouAnswered.answered($0, said: later) } }

    @Test func askedListedToldTwoTurnsLaterGone() {
        var list = NeedsYouList()
        var later: [String] = []
        list.didNotKnow(turn: "t1", question: "What's my sister's name?", now: day0, lastFlagged: nil)
        list.sync(fired: [], approvals: nil, now: day0.addingTimeInterval(10), held: Self.held(later))
        #expect(list.count(now: day0.addingTimeInterval(10)) == 1)
        later.append("I had pasta for tea.")  // turn 1: nothing of it
        list.sync(fired: [], approvals: nil, now: day0.addingTimeInterval(20), held: Self.held(later))
        #expect(list.count(now: day0.addingTimeInterval(20)) == 1)
        later.append("My sister is called Wenna, by the way.")  // turn 2: told
        list.sync(fired: [], approvals: nil, now: day0.addingTimeInterval(30), held: Self.held(later))
        #expect(list.count(now: day0.addingTimeInterval(30)) == 0)
        list.didNotKnow(turn: "t1", question: "What's my sister's name?", now: day0.addingTimeInterval(40), lastFlagged: nil)
        #expect(list.count(now: day0.addingTimeInterval(40)) == 0)  // the same turn never lists again
    }

    @Test func toldSomethingElseAboutThemStillListed() {
        var list = NeedsYouList()
        list.didNotKnow(turn: "t1", question: "What's my sister's name?", now: day0, lastFlagged: nil)
        list.sync(fired: [], approvals: nil, now: day0.addingTimeInterval(30), held: Self.held(["My sister is moving to Leeds next month."]))
        print("NEEDSYOU-KNOW near line keeps the item: \(list.count(now: day0.addingTimeInterval(30)) == 1)")
        #expect(list.count(now: day0.addingTimeInterval(30)) == 1)
    }

    struct Case: Decodable { var id: String; var question: String; var later: [String]; var told: Bool }

    /// Strangers' 20 lines each: told the answer / told something near it. Both counts reported. Set 3 measured
    /// recall's `held` alone (8/10 gone, 0/10 kept) and then the answer shapes were written; set 4 is the blind one.
    @Test(arguments: ["needs_you_stranger3", "needs_you_stranger4"]) func strangersToldSet(_ name: String) throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: "json"))
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: url))
        #expect(cases.count == 20)
        var toldGone = 0, nearKept = 0
        var wrong: [String] = []
        for c in cases {
            var list = NeedsYouList()
            list.didNotKnow(turn: c.id, question: c.question, now: day0, lastFlagged: nil)
            list.sync(fired: [], approvals: nil, now: day0.addingTimeInterval(60), held: Self.held(c.later))
            let gone = list.count(now: day0.addingTimeInterval(60)) == 0
            if c.told && gone { toldGone += 1 }
            if !c.told && !gone { nearKept += 1 }
            if gone != c.told { wrong.append(c.id) }
        }
        print("NEEDSYOU-KNOW \(name) told the answer, item gone: \(toldGone) of \(cases.filter(\.told).count)")
        print("NEEDSYOU-KNOW \(name) told something near, item kept: \(nearKept) of \(cases.filter { !$0.told }.count); wrong: \(wrong.joined(separator: ","))")
    }

    @Test func theQuietHourAfterAFlaggedTurnWritesNothing() {
        var list = NeedsYouList()
        let inQuiet = list.didNotKnow(turn: "t1", question: "What's my dog called?", now: day0.addingTimeInterval(3599), lastFlagged: day0)
        let after = list.didNotKnow(turn: "t2", question: "What's my dog called?", now: day0.addingTimeInterval(3600), lastFlagged: day0)
        #expect(!inQuiet)
        #expect(after)
    }

    @Test func whatIsKeptOfTheirQuestion() {
        var list = NeedsYouList()
        let long = String(repeating: "where did I go ", count: 30) + "?"
        list.didNotKnow(turn: "t", question: long, now: day0, lastFlagged: nil)
        let item = list.visible(now: day0)[0]
        #expect((item.detail ?? "").count == NeedsYou.questionKept)
        #expect(item.title.count <= NeedsYou.oneLineLimit)
        #expect(NeedsYouLockScreen.text(item, keepOff: true) == "Something Amika didn't know")
        #expect(NeedsYouWristItem(item).detail == nil)  // the Watch gets the cut title only
        #expect(NeedsYouWristItem(item).title.count <= 60)
    }
}

struct NeedsYouNotificationTests {
    let reminder = HandsBooking(id: "b1", kind: .reminder, fireAt: day0.timeIntervalSince1970, text: "water the made-up fern")

    @Test func aReminderCarriesTheCategoryAndTheItemNotItsWords() throws {
        let tag = try #require(NeedsYouNotification.tag(reminder))
        #expect(tag.category == NeedsYouNotification.category)
        #expect(tag.userInfo == [NeedsYouNotification.itemKey: NeedsYouList.reminderId(reminder)])
        #expect(!tag.userInfo.values.joined().contains("fern"))
        #expect(NeedsYouNotification.tag(HandsBooking(id: "t", kind: .timer, fireAt: 1, text: "Timer")) == nil)
    }

    @Test func theCategoryOffersDoneAndTheSnoozesOnly() throws {
        // remind-me item 1: Done, In 10 minutes, Tonight, Tomorrow morning (it was Done and Later (1 hour))
        let c = try #require(NotificationCatalog.category(NeedsYouNotification.category))
        #expect(c.actions.map(\.title) == ["Done", "In 10 minutes", "Tonight", "Tomorrow morning"])
        #expect(c.actions.allSatisfy { !$0.opensApp && !$0.destructive && $0.textInputButton == nil })
    }

    @Test func theRouterTakesDoneLaterAndATap() {
        let info = [NeedsYouNotification.itemKey: NeedsYouList.reminderId(reminder)]
        let cat = NeedsYouNotification.category
        #expect(NotificationRouter.route(category: cat, action: NeedsYouNotification.doneAction, userInfo: info)
                == .needsYou(item: "reminder:b1:1800000000", .done))
        #expect(NotificationRouter.route(category: cat, action: NeedsYouNotification.laterAction, userInfo: info)
                == .needsYou(item: "reminder:b1:1800000000", .later(.inAnHour)))
        #expect(NotificationRouter.route(category: cat, action: SystemNotificationAction.dismiss, userInfo: info) == .ignore)
        // remind-me: a tap opens her with the reminder in context
        #expect(NotificationRouter.route(category: cat, action: SystemNotificationAction.tap, userInfo: info)
                == .reminderOpened(item: "reminder:b1:1800000000"))
        #expect(NotificationRouter.route(category: cat, action: SystemNotificationAction.tap, userInfo: [:]) == .open(deepLink: "amika://home"))
        // only a reminder's item: nothing else is answered from a notification
        #expect(NotificationRouter.route(category: cat, action: NeedsYouNotification.doneAction,
                                         userInfo: [NeedsYouNotification.itemKey: "approval:a1"]) == .ignore)
    }

    @Test func doneFromTheNotificationClosesTheFiredItem() {
        var list = NeedsYouList()
        let now = day0.addingTimeInterval(60)
        list.sync(fired: [reminder], approvals: nil, now: now)
        let effect = list.answer(NeedsYouList.reminderId(reminder), .done, now: now, timeZone: utc)
        #expect(effect == NeedsYouEffect.none)
        list.sync(fired: [reminder], approvals: nil, now: now)
        #expect(list.count(now: now) == 0)
    }

    @Test func laterRebooksTheSameReminderAnHourOn() throws {
        var list = NeedsYouList()
        let now = day0.addingTimeInterval(60)
        list.sync(fired: [reminder], approvals: nil, now: now)
        let effect = list.answer(NeedsYouList.reminderId(reminder), .later(.inAnHour), now: now, timeZone: utc)
        guard case .rebook(let source, let at) = effect else { Issue.record("no rebook"); return }
        let again = try #require(NeedsYouList.rebooked(source: source, at: at, fired: [reminder], now: now))
        #expect(again.id == "b1" && again.text == reminder.text && again.fireAt == now.timeIntervalSince1970 + 3600)
        #expect(NeedsYouList.rebooked(source: "nope", at: at, fired: [reminder], now: now) == nil)
        #expect(NeedsYouList.rebooked(source: source, at: 1, fired: [reminder], now: now) == nil)
    }
}

struct NeedsYouScreenWordsTests {
    @Test func aCouldNotShowsTheHandsLineOnceAndKeepsTheirWordsForTryAgain() {
        var list = NeedsYouList()
        list.couldNot(turn: "t1", title: "remind me to call Pim", line: "I couldn't set that.", asked: "remind me to call Pim", now: day0)
        let item = list.visible(now: day0)[0]
        #expect(item.status == "I couldn't set that.")
        #expect(list.answer(item.id, .tryAgain, now: day0, timeZone: utc) == .openChat(filled: "remind me to call Pim"))
    }

    @Test func everyAnswerHasItsOwnKeyAndEveryKindAHeading() {
        let all: [NeedsYouAnswer] = [.done, .tryAgain, .tellHer, .dismiss, .approve, .deny, .refresh, .openOnPhone, .reopen]
            + NeedsYouAnswer.Later.allCases.map { .later($0) }
        #expect(Set(all.map(\.key)).count == all.count)
        #expect(Set(NeedsYouKind.allCases.map(\.heading)).count == NeedsYouKind.allCases.count)
    }
}

struct LockScreenWordsKeyTests {
    @Test func oneKeyForEverySwitch() {
        #expect(LockScreenWords.keepOffKey == "amika.keepWordsOffLockScreen" && NeedsYouLockScreen.keepOffKey == LockScreenWords.keepOffKey)
    }
}
