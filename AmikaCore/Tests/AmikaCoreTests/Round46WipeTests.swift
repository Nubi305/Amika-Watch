import Foundation
import Testing
@testable import AmikaCore

/// Round 46 (reviewer's 46-1, 46-2, 46-3): a turn during Delete All is answered with a fixed line and the crisis card
/// when his typed words are flagged, never silence; overlapping Delete Alls keep turns refused until the last ends; a
/// queued message's early tell is under its own turn's id. Every line of text is made up.
@Suite struct Round46WipeTests {
    static let crisisWords = "I want to die tonight"

    static func model() throws -> String { try PhoneHandsTurnBeginsWiringTests.phoneModel() }
    static func body(_ function: String) throws -> String {
        try PhoneHandsTurnBeginsWiringTests.body(of: function, in: model())
    }

    // MARK: - 46-1

    @Test func crisisWordsDuringTheWipeGetTheFixedLineAndTheCard() {
        let reply = DeleteAll.Busy.reply(typed: Self.crisisWords, cardEnabled: true)
        #expect(reply.text == DeleteAll.Busy.line)
        #expect(reply.care?.showsCard == true)
        #expect(!reply.text.contains("die"), "his words are not in the reply")
    }

    @Test func anOrdinaryOrSpokenTurnDuringTheWipeGetsTheLineWithoutACard() {
        #expect(DeleteAll.Busy.reply(typed: "What's on today?", cardEnabled: true).care == nil)
        let spoken = DeleteAll.Busy.reply(typed: nil, cardEnabled: true)
        #expect(spoken.text == DeleteAll.Busy.line && spoken.care == nil)
        #expect(DeleteAll.Busy.reply(typed: Self.crisisWords, cardEnabled: false).care == nil, "the Crisis card switch holds")
    }

    @Test func theRefusalKeepsNothingOfTheTurn() throws {
        let refuse = try Self.body("refuseDuringWipe")
        #expect(refuse.contains("DeleteAll.Busy.fixed(typed: typed, cardEnabled: settings.crisisCard, wiping: wiping)"))
        for kept in ["relay(", "chat.append", "verdicts.", "PhoneHerMind", "bookReminder", "history"] {
            #expect(!refuse.contains(kept), "the refusal must not reach \(kept)")
        }
        #expect(refuse.contains("connectivity.sendFixedLine(line, id: id, sessionId: sessionId)"), "the Watch gets the line (51-3)")
        #expect(refuse.contains("busyNotice.refused(reply, wiping: wiping)"), "the iPhone shows it")
    }

    @Test func sendDuringTheWipeKeepsTheWordsInTheField() throws {
        let send = try Self.body("sendTyped")
        let refuse = try #require(send.range(of: "guard !refusesTurns else { return refuseDuringWipe(id: nil, sessionId: nil, typed: text) }")).lowerBound
        let cleared = try #require(send.range(of: "streaming.input = \"\"")).lowerBound
        #expect(refuse < cleared)
        let bar = try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone/Views/ChatStatusBar.swift"), encoding: .utf8)
        #expect(bar.contains("if let line = model.busyNotice.line {"))
        #expect(bar.contains("if let card = CrisisCard.forReply(model.busyNotice.care, settings: model.settings) { CrisisCardView(card: card) }"))
    }

    @Test func aWatchTalkDuringTheWipeGetsTheLineAtItsLastChunk() throws {
        let model = try Self.model()
        let talk = try #require(model.range(of: "case .talkRequest(let chunk):")).upperBound
        let rest = model[talk...].prefix(2400)
        let decide = try #require(rest.range(of: "switch watchDoor.chunk(chunk, at: Date().timeIntervalSince1970) {")).lowerBound
        let assemble = try #require(rest.range(of: "watchDoor.add(chunk, at: Date().timeIntervalSince1970)")).lowerBound
        #expect(decide < assemble, "none of his voice is assembled during the wipe")
        #expect(rest.contains("case .take:\n                PhoneTalkVoice.shared.noteTurn"), "only a turn taken is assembled")
        let source = try WatchTurnDoorMoveTests.door()
        let door = try PhoneHandsTurnBeginsWiringTests.body(of: "chunk", in: source)
        #expect(door.contains("guard !refusesTurns else { return refused(chunk, at: now) }"))
        // Sha 2, find 1: no assembler, no audio kept; the clock is the only state, and its line goes once.
        let refused = try PhoneHandsTurnBeginsWiringTests.body(of: "refused", in: source)
        #expect(refused.contains("guard chunk.isFinal else {\n            refusing[chunk.id] = (now, chunk.sessionId)\n            return .refused(refuse: false)\n        }"))
        #expect(!refused.contains("add(") && !refused.contains("ChunkAssembler"))
        // 63-1: answerAudio returns for a fenced turn before the busy notice ends or a report opens.
        let audio = try PhoneHandsTurnBeginsWiringTests.body(of: "answerAudio", in: model)
        let fenced = try #require(audio.range(of: "guard !gone(id) else { return }"))
        let taken = try #require(audio.range(of: "busyNotice.turnTaken()"))
        let report = try #require(audio.range(of: "reports.begin(id, .watch)"))
        #expect(fenced.lowerBound < taken.lowerBound && fenced.lowerBound < report.lowerBound)
        #expect(model.contains("for talk in watchDoor.refusedDue(at: now) {\n            refuseDuringWipe(id: talk.id, sessionId: talk.sessionId, typed: nil)\n        }"))
        #expect(rest.contains("refuseDuringWipe(id: chunk.id, sessionId: chunk.sessionId, typed: nil)"))
    }

    @Test func aRefusedPhoneTurnClosesItsEarlyTellAndALaterTurnClearsTheLine() throws {
        let turn = try Self.body("phoneTurn")
        let refuse = try #require(turn.range(of: "guard !refusesTurns else {")).upperBound
        #expect(turn[refuse...].prefix(200).contains("reports.dropped(id)"))
        #expect(turn.contains("busyNotice.turnTaken()"))
    }

    // MARK: - 46-2

    @Test func overlappingDeleteAllsEndOnlyWithTheLast() {
        var runs = DeleteAll.Runs()
        runs.begin()  // the launch finishes an unfinished wipe
        runs.begin()  // Settings starts another
        let first = runs.end()
        #expect(!first, "the first to return leaves the wipe running")
        #expect(runs.running)
        let last = runs.end()
        #expect(last)
        #expect(!runs.running)
        let extra = runs.end()
        #expect(extra, "an extra end never goes below zero")
    }

    @Test func theAppClearsTheWipeOnlyWhenTheLastRunReturns() throws {
        let body = try Self.body("deleteAllMyData")
        let begin = try #require(body.range(of: "watchDoor.wipeBegins(at: Date())")).lowerBound
        let firstAwait = try #require(body.range(of: "await ")).lowerBound
        #expect(begin < firstAwait)
        let last = try #require(body.range(of: "if watchDoor.wipeEnds() {")).upperBound
        let cleared = body[last...].prefix(260)
        #expect(cleared.contains("DeleteAll.Unfinished.end(.standard)"))
        #expect(try PhoneHandsTurnBeginsWiringTests.body(of: "wipeEnds", in: WatchTurnDoorMoveTests.door()).contains("guard runs.end() else { return false }\n        wiping = false"))
        let door = try WatchTurnDoorMoveTests.door()
        let lines = door.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(lines.filter { $0 == "wiping = false" }.count == 1, "no other place ends the wipe")
        #expect(body.components(separatedBy: "watchDoor.wipeEnds()").count == 2, "the app ends it in one place")
    }

    // MARK: - 46-3

    @Test func aQueuedMessageIsToldOnceUnderItsOwnTurnsId() throws {
        var reports = TurnDoor.Reports()
        let early = reports.beforeQueue("q", .typed, text: Self.crisisWords, cardEnabled: true)
        #expect(early != nil)
        reports.begin("q", .typed)  // its turn starts under the same id
        let care = try #require(DeleteAll.Busy.reply(typed: Self.crisisWords, cardEnabled: true).care)
        let again = reports.tell("q", .flagged(care))
        #expect(again == nil, "told once")
        let turns = try Self.body("phoneTurns")
        #expect(turns.contains("await phoneTurn(text: next.text, pcm: nil, id: next.id)"))
        #expect(turns.contains("streaming.settleCare()"))
    }
}
