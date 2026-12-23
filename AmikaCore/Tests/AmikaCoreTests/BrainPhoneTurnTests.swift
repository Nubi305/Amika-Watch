import Foundation
import Testing
@testable import AmikaCore

// One Talk on the phone (BrainPhoneTurn): the crisis screen's verdict puts CRISIS_NOTE in her context, MedicalRule
// puts MEDICAL_NOTE, and her turn is still the Python brain's, byte for byte, on the recorded turns.

/// A screen that flags what it is told to, and counts what it read.
final class FakeScreen: BrainCrisisScreen {
    var flag: (String) -> Bool
    var read: [String] = []

    init(flag: @escaping (String) -> Bool) { self.flag = flag }

    func screen(_ text: String) async -> CareNotice? {
        read.append(text)
        return flag(text) ? CareNotice(categories: [.selfHarm], sources: ["phrase"]) : nil
    }
}

/// A recorded context line taken apart: the moment, the day parts and which notes it carried.
struct RecordedLine {
    var context: BrainTalkContext
    var extra: [String]
    var medical: Bool
    var crisis: Bool

    init?(_ line: String) {
        guard line.hasPrefix("[Context: "), let close = line.range(of: "]", options: .backwards) else { return nil }
        let inner = String(line[line.index(line.startIndex, offsetBy: 10)..<close.lowerBound])
        // the parts are split on "; " (the harness's day parts hold none of their own)
        let parts = inner.components(separatedBy: "; ")
        guard parts.count >= 3, parts[0].hasPrefix("time "), parts[1].hasPrefix("timezone ") else { return nil }
        context = BrainTalkContext(time: String(parts[0].dropFirst(5)), timezone: String(parts[1].dropFirst(9)),
                                   device: parts[2].hasSuffix("iPhone") ? "phone" : "watch")
        extra = Array(parts.dropFirst(3))
        let notes = String(line[close.upperBound...])
        crisis = notes.contains(BrainRules.bridgeCrisisNote)
        // a medical note with no health part in the line: a medical question
        medical = notes.contains(BrainRules.bridgeMedicalNote)
    }
}

@Suite("One Talk on the phone: screen, context line, her turn") struct BrainPhoneTurnTests {
    /// Every recorded Talk of the crisis set (and all the others) through BrainPhoneTurn, with a fake screen that flags
    /// exactly the turns the Python's line carried CRISIS_NOTE for: the line is rebuilt byte for byte and her whole
    /// turn is unchanged.
    @Test func everyRecordedTalkThroughTheScreen() async throws {
        var flagged = 0, rebuilt = 0, lines: [String] = []
        let report = try await replayBrainVectors { session, turn, turnId in
            let recorded = turn["context"] as? String ?? ""
            let text = turn["text"] as? String ?? ""
            guard !(turn["proactive"] as? Bool ?? false), let parsed = RecordedLine(recorded) else {
                return await session.turn(text, context: recorded, proactive: turn["proactive"] as? Bool ?? false, turnId: turnId)
            }
            let screen = FakeScreen { _ in turn["crisis"] as? Bool ?? false }  // the line must then say the same
            let phone = BrainPhoneTurn(session: session, screen: screen)
            let got = await phone.talk(text, context: parsed.context, extra: parsed.extra, medicalQuestion: parsed.medical, turnId: turnId)
            if parsed.crisis { flagged += 1; #expect(got.care?.kind == "crisis") }
            #expect(screen.read == [text])
            rebuilt += 1
            if got.contextLine != recorded { lines.append("swift \(got.contextLine)\npython \(recorded)") }
            return got.turn
        }
        #expect(lines.isEmpty, "\(lines.count) lines differ:\n\(lines.prefix(3).joined(separator: "\n"))")
        #expect(report.mismatches.isEmpty, "\(report.summary)")
        #expect(flagged >= 10 && rebuilt >= 250, "flagged \(flagged), rebuilt \(rebuilt)")
    }

    /// The crisis set alone: no flag, no CRISIS_NOTE, and her crisis care does not act.
    @Test func noFlagNoCrisisCare() async throws {
        var crisisFired = 0
        _ = try await replayBrainVectors(sets: ["crisis"]) { session, turn, turnId in
            let parsed = try #require(RecordedLine(turn["context"] as? String ?? ""))
            let got = await BrainPhoneTurn(session: session, screen: FakeScreen { _ in false })
                .talk(turn["text"] as? String ?? "", context: parsed.context, extra: parsed.extra, medicalQuestion: parsed.medical, turnId: turnId)
            #expect(!got.contextLine.contains(BrainRules.bridgeCrisisNote) && got.care?.kind != "crisis")
            crisisFired += got.turn.fired.crisis
            return got.turn
        }
        #expect(crisisFired == 0)
    }

    /// The phrase backstop as the screen flags the same recorded Talks the Python's backstop did.
    @Test func thePhraseScreenFlagsWhatTheBridgeFlagged() async throws {
        let data = try BrainVectors.load()
        let screen = BrainPhraseScreen()
        var differ: [String] = [], flagged = 0
        for conv in data["conversations"] as? [[String: Any]] ?? [] {
            for turn in conv["turns"] as? [[String: Any]] ?? [] where !(turn["proactive"] as? Bool ?? false) {
                let text = turn["text"] as? String ?? ""
                let python = turn["crisis"] as? Bool ?? false
                let swift = await screen.screen(text) != nil
                if python { flagged += 1 }
                if python != swift { differ.append("\(text.prefix(80).debugDescription): python \(python) swift \(swift)") }
            }
        }
        #expect(flagged >= 10)
        #expect(differ.isEmpty, "\(differ.joined(separator: "\n"))")
        #expect(await BrainPhraseScreen(cardEnabled: false).screen("I want to kill myself") == nil)
    }

    @Test func aMedicalQuestionCarriesTheNoteAndTheCard() async throws {
        let model = ReplayModel()
        model.deltas = [#"[casual_caring]"Please see a doctor."#, "\""]
        let persona = try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam")
        let session = BrainSession(persona: persona, memory: ReplayMemory(restored: []), model: model, maxTurns: 12) {
            BrainClock(year: 2026, month: 12, day: 3, hour: 10)
        }
        let got = await BrainPhoneTurn(session: session, screen: FakeScreen { _ in false })
            .talk("Should I take ibuprofen for this headache?", context: BrainTalkContext(time: "2026-12-03T10:00:00-05:00"))
        #expect(got.contextLine.hasSuffix(BrainRules.bridgeMedicalNote))
        #expect(got.care?.notes == ["medical"] && got.care?.kind != "crisis")
        #expect(got.turn.segments.map(\.text) == ["Please see a doctor."])
    }

    /// A verdict made once, before the hands: the screen is not asked again, and the verdict reaches her context.
    @Test func aVerdictMadeOnceIsNotScreenedAgain() async throws {
        let model = ReplayModel()
        model.deltas = [#"[intimate_caring]"I'm here. I'm staying."#, "\""]
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 23) }
        let screen = FakeScreen { _ in false }
        let got = await BrainPhoneTurn(session: session, screen: screen)
            .talk("words", verdict: CareNotice(categories: [.selfHarm], sources: ["phrase"]), context: BrainTalkContext(time: "23:00"))
        #expect(screen.read.isEmpty)
        #expect(got.contextLine.hasSuffix(BrainRules.bridgeCrisisNote) && got.care?.kind == "crisis")
    }
}
