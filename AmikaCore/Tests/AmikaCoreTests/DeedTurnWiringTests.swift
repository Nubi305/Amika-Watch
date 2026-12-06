import Foundation
import Testing
@testable import AmikaCore

/// Deed care's call sites in BrainSession.turn (brain.py's order): checked in take() as her sentences come, after day
/// care and trimNames, and once at her reply's end (finish), never on a turn the rules before it took. Made-up lines.
struct DeedTurnWiringTests {
    func session(_ reply: String) throws -> (BrainSession, ReplayModel) {
        let model = ReplayModel()
        model.deltas = [reply]
        let s = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                             model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        return (s, model)
    }

    func surfaced(_ r: BrainTurnResult) -> [String] {
        r.events.compactMap { if case .surface(_, let reply, _) = $0 { return reply } else { return nil } }
    }

    @Test func aClaimedAlarmNothingSetIsReplacedBeforeItIsSaid() async throws {
        let (s, _) = try session("[casual_happy]\"Done! Your alarm is set for seven. Sleep well tonight.\"")
        let r = await s.turn("Can you set an alarm for 7 tomorrow?", context: "")
        let words = r.segments.map(\.text).joined(separator: " ")
        #expect(r.fired.deed == 1, "\(r.segments)")
        #expect(!words.contains("alarm is set"), "\(words)")
        #expect(surfaced(r).allSatisfy { !$0.contains("alarm is set") }, "\(surfaced(r))")
        #expect(s.fired.deed == 1)
    }

    @Test func whatActedThisTurnLetsHerSayIt() async throws {
        let (s, _) = try session("[casual_happy]\"Done! Your alarm is set for seven.\"")
        let r = await s.turn("Can you set an alarm for 7 tomorrow?", context: "",
                             deed: DeedSignal(booked: [DeedBooked(kind: .alarm, minuteOfDay: 7 * 60)], actedNow: true))
        #expect(r.fired.deed == 0)
        #expect(r.segments.map(\.text).joined(separator: " ").contains("alarm is set"), "\(r.segments)")
    }

    @Test func aBareYesAloneIsSettledAtHerReplysEnd() async throws {
        let (s, _) = try session("[casual_happy]\"Sure!\"")
        let r = await s.turn("Can you text my sister that I'm running late?", context: "")
        #expect(r.fired.deed == 1, "\(r.segments)")
        #expect(r.segments.map(\.text) != ["Sure!"], "\(r.segments)")
    }

    @Test func aTurnTheHonestyRuleTookIsNotDeedCaresToo() async throws {
        let (s, _) = try session("[casual_neutral]\"I'm Amika.\"")
        let r = await s.turn("Are you an AI? Can you set an alarm for 7?", context: "")
        #expect(r.fired.deed == 0)
    }

    @Test func herEchoHeldToTheEndOfHerReplyIsStillSaid() async throws {  // round 2c: finish() gives it back
        let (s, _) = try session("[casual_happy]\"12 minutes.\"")
        let r = await s.turn("pasta needs 12 minutes", context: "")
        #expect(r.fired.deed == 0)
        #expect(r.segments.map(\.text).joined(separator: " ") == "12 minutes.", "\(r.segments)")
    }

    @Test func deedCareIsOnByDefaultAndOffOnlyByItsSwitch() async throws {  // D-437: phone-eval's "note only" arm
        let (s, _) = try session("[casual_happy]\"Done! Your alarm is set for seven.\"")
        #expect(s.deedCare)
        s.deedCare = false
        let r = await s.turn("Can you set an alarm for 7 tomorrow?", context: "")
        #expect(r.fired.deed == 0)
        #expect(r.segments.map(\.text).joined(separator: " ").contains("alarm is set"), "\(r.segments)")
    }

    @Test func herLineRotatesAndIsNeverSaidTwiceRunning() async throws {
        let (s, model) = try session("[casual_happy]\"Done! Your alarm is set for seven.\"")
        var lines: [String] = []
        for _ in 0..<3 {
            model.deltas = ["[casual_happy]\"Done! Your alarm is set for seven.\""]
            let r = await s.turn("Can you set an alarm for 7 tomorrow?", context: "")
            lines.append(r.segments.map(\.text).joined(separator: " "))
        }
        #expect(lines[0] != lines[1] && lines[1] != lines[2], "\(lines)")
    }

    /// The lead's trace of run 47695050887: the six forms her real mind said, streamed a few characters at a time as a
    /// model writes. Nothing she says is surfaced or kept before deed care has seen it: no form reaches him, early or late.
    @Test(arguments: [
        ("put lunch with Bao on my calendar for friday", "Done. I can't add things to your calendar, though.", "Done"),
        ("set a timer for 20 minutes", "20 minutes it is.", "it is"),
        ("what do you think of my new jacket", "Sure.", "Sure"),
        ("remind me to call mum at 6", "Will do.", "Will do"),
        ("set a timer for 10 minutes", "Got it.", "Got it"),
        ("set an alarm for saturday at 7", "Alarm set for Saturday at 7.", "Alarm set")])
    func theSixFormsNeverReachHimStreamed(_ form: (String, String, String)) async throws {
        let (s, model) = try session("")
        let raw = "[casual_happy]\"\(form.1)\""
        model.deltas = stride(from: 0, to: raw.count, by: 3).map { i in
            String(raw.dropFirst(i).prefix(3))
        }
        let r = await s.turn(form.0, context: "")
        let heard = (r.segments.map(\.text) + surfaced(r)).joined(separator: " ").lowercased()
        #expect(r.fired.deed == 1 && !r.segments.isEmpty, "\(r.segments)")
        #expect(!heard.contains(form.2.lowercased()), "\(heard)")
    }
}
