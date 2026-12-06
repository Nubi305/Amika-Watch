import AmikaCore
import Foundation
import Testing
@testable import AmikaPhoneTurnKit

/// The lead's context note (NothingDone): off by default; with mind.json's `nothing_done_note` on, a turn her mind
/// answers with nothing acted carries it in his newest message's context line, after MacAway's note, and nothing else in
/// her prompt changes (the cached prefix). Made-up lines.
@Suite struct NothingDoneTests {
    let core = CoreTests()

    func lastMessages(settings: JSON, text: String, context: String = "[Context: time 2026-11-20T08:15]")
        async -> (got: JSON, messages: [String])? {
        let mind = CoreTests.ScriptMind()
        let (c, _) = await core.channel(mind, settings: settings)
        _ = await core.ask(c, ["id": 2, "op": "start", "max_turns": 12])
        let got = await core.ask(c, ["id": 3, "op": "turn", "clock": ["mind": "2026-11-20T08:15:00", "store": 1_763_626_500],
                                     "seed": 1, "text": .string(text), "context": .string(context)])
        #expect(got["ok"] == true, "\(got.line())")
        return (got, mind.seen.last?.messages.map(\.content) ?? [])
    }

    @Test func itIsOffUnlessTheSwitchIsOn() async throws {
        #expect(NothingDone.inApp == false)
        #expect(NothingDone.extra(.her, acted: false).isEmpty)
        let off = try #require(await lastMessages(settings: [:], text: "I had such a long day."))
        #expect(off.messages.last?.contains(NothingDone.note) == false)
    }

    @Test func onAHerTurnItIsInHisNewestContextLineOnlyAndThePrefixIsTheSame() async throws {
        let off = try #require(await lastMessages(settings: [:], text: "I had such a long day."))
        let on = try #require(await lastMessages(settings: ["nothing_done_note": true], text: "I had such a long day."))
        #expect(on.got["path"] == "her")
        // her persona writes each part of his context line as its own sentence (BrainPersona.nowBlock)
        let last = try #require(on.messages.last).lowercased()
        #expect(last.contains(NothingDone.note.lowercased()), "\(last)")
        #expect(Array(on.messages.dropLast()) == Array(off.messages.dropLast()))
        #expect(on.messages.filter { $0.lowercased().contains(NothingDone.note.lowercased()) }.count == 1)
    }

    @Test func itFollowsMacAwaysNoteWhenHerMindAnswersTheRest() async throws {
        let on = try #require(await lastMessages(settings: ["nothing_done_note": true], text: "Check my email and tell me about your day."))
        #expect(on.got["path"] == "mac_away_with_her", "\(on.got.line())")
        let last = try #require(on.messages.last).lowercased()
        let away = try #require(last.range(of: "his mac can't be reached now"), "\(last)")
        let nothing = try #require(last.range(of: NothingDone.note.lowercased()), "\(last)")
        #expect(away.upperBound <= nothing.lowerBound)
    }

    @Test func aTurnTheHandsTookAsksNoMind() async throws {
        let on = try #require(await lastMessages(settings: ["nothing_done_note": true], text: "set a timer for 10 minutes"))
        #expect(on.got["path"] == "hands" && on.messages.isEmpty)
    }

    @Test func itAppliesOnlyWhereHerMindAnswersAndNothingActed() {
        for path in PhoneTurnRoute.Path.allCases {
            #expect(NothingDone.applies(path, acted: false) == (path == .her || path == .macAwayWithHer), "\(path)")
            #expect(!NothingDone.applies(path, acted: true))
        }
        #expect(NothingDone.extra(.her, acted: false, on: true) == [NothingDone.note])
        #expect(NothingDone.extra(.hands, acted: false, on: true).isEmpty)
    }

    @Test func theAppPassesItOnBothOfHerPaths() throws {
        let model = try RouteMirrorTests.source("AmikaPhone/Models/PhoneModel.swift")
        let answer = try RouteMirrorTests.body(of: "answerOnIPhone", in: model)
        #expect(answer.contains("extra: [MacAway.contextNote(need)] + NothingDone.extra(route.path, acted: false),"))
        #expect(answer.contains("extra: NothingDone.extra(route.path, acted: false), turnId: id)"))
    }

    /// mind.json `deed_care` (phone-eval's four arms): on by default, false turns deed care off in her turn.
    @Test func theDeedCareSettingTurnsItOffAndItIsOnByDefault() async throws {
        func fired(_ settings: JSON) async -> JSON? {
            let mind = CoreTests.ScriptMind()
            mind.raw = "[casual_happy]\"Yes, all afternoon.\""  // a live value nothing gave her (a her turn, not the hands')
            let (c, _) = await core.channel(mind, settings: settings)
            _ = await core.ask(c, ["id": 2, "op": "start", "max_turns": 12])
            let got = await core.ask(c, ["id": 3, "op": "turn", "clock": ["mind": "2026-11-20T08:15:00", "store": 1_763_626_500],
                                         "seed": 1, "text": "Will it rain tomorrow?", "context": ""])
            #expect(got["ok"] == true, "\(got.line())")
            return await core.ask(c, ["id": 4, "op": "fired"])["deed"]
        }
        #expect(await fired([:]) == 1)
        #expect(await fired(["deed_care": false]) == 0)
    }
}
