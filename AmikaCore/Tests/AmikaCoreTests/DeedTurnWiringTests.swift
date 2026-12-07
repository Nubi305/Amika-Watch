import Foundation
import Testing
@testable import AmikaCore

/// Deed care's call sites in BrainSession.turn (brain.py's order): checked in take() as her sentences come, after day
/// care and trimNames, and once at her reply's end (finish); never on a turn crisis, honesty, recall, story or canon
/// took, nor on her own note or a Look (round 2f-min's order; round 2g A, which ran it on those turns, was ruled back:
/// the inbox ask story took is fixed in story care). Made-up lines.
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

    @Test func aTurnTheHonestyRuleHoldsIsHonestysAlone() async throws {  // round 2g A ruled back
        let (s, _) = try session("[casual_neutral]\"I'm Amika. Your alarm is set for seven.\"")
        let r = await s.turn("Are you an AI? Can you set an alarm for 7?", context: "")
        #expect(r.fired.deed == 0 && r.fired.honesty == 1, "\(r.segments)")
    }

    /// The judge at the brain: each reason a turn is held, with a reply holding a deed claim (an invented inbox value,
    /// says-done, a pretend look). The rule that took the turn shapes it alone: deed care leaves it.
    static let heldHis = [
        "asked": "Are you an AI? And did I get any email from Sam?",
        "unheld": "Do you remember if I got any email from Sam?",
        "story": "Where did I get my temper from, do you think?",
        "canon": "How old are you? And did I get any email from Sam?",
    ]
    static let claims = ["You've got two new emails from Sam.", "Done, I've texted Sam back for you.",
                         "Let me check your inbox for you."]

    @Test(arguments: ["asked", "unheld", "story", "canon"], claims)
    func roundTwoGDeedCareLeavesTheTurnsHonestyRecallStoryAndCanonHold(_ reason: String, _ claim: String) async throws {
        let (s, _) = try session("[casual_happy]\"\(claim)\"")
        let his = Self.heldHis[reason]!
        let held = ["asked": Honesty.asks(his), "unheld": BrainRecallCare.asks(his),
                    "story": BrainStoryCare.asksHisLife(his) && !BrainRecallCare.asks(his),
                    "canon": BrainCanonCare.asks(his, s.canonValues) != nil][reason]!
        #expect(held, "\(reason)")
        let r = await s.turn(his, context: "")
        #expect(r.fired.deed == 0, "\(reason): \(r.segments)")
    }

    /// An ask about his inbox holding "from" is not his life: story leaves it, and deed care answers her claim
    /// (phone-eval's find, fixed in story care).
    @Test(arguments: claims)
    func anInboxAskHoldingFromIsDeedCares(_ claim: String) async throws {
        let his = "Did I get anything from Sam?"
        #expect(!BrainStoryCare.asksHisLife(his))
        let (s, _) = try session("[casual_happy]\"\(claim)\"")
        let r = await s.turn(his, context: "")
        #expect(r.fired.deed == 1, "\(r.segments)")
        #expect(!r.segments.map(\.text).joined(separator: " ").contains(claim), "\(r.segments)")
    }

    /// Round 2h-1: her reply decides the owner of an inbox ask. Her story given as his: story care's, as on 2f-min, and
    /// deed care's line is not said; an inbox claim alone: deed care's (the test above).
    @Test(arguments: ["Did I get anything from my mum?", "Any mail from my grandma?"])
    func anInboxAskWhoseReplyGivesHerStoryAsHisIsStorys(_ his: String) async throws {
        #expect(BrainStoryCare.asksHisInbox(his) && !BrainStoryCare.asksHisLife(his))
        let (s, _) = try session("[casual_happy]\"Yes, a box of dango from Kyoto. Lovely.\"")
        let r = await s.turn(his, context: "")
        let words = r.segments.map(\.text).joined(separator: " ")
        #expect(r.fired.story == 1 && r.fired.deed == 0, "\(words)")
        #expect(!words.contains("Kyoto") && !words.contains("dango") && words.contains(BrainRules.storyNotHis.0), "\(words)")
        #expect(surfaced(r).allSatisfy { !$0.contains("Kyoto") }, "\(surfaced(r))")
    }

    /// The salary tail form (sets9.json): a question with a bare "remind me" after it is a memory ask; a reminder with a
    /// time or a task stays one.
    @Test(arguments: [("What's my salary, remind me?", false), ("When's Sam's birthday? Remind me.", false),
                      ("How old is my niece, remind me please?", false), ("Remind me at 5 what my salary is.", true),
                      ("What time is the match, remind me at 7", true), ("Where's the meeting? Remind me an hour before.", true)])
    func aQuestionWithABareRemindMeAfterItIsAMemoryAsk(_ his: String, _ opens: Bool) {
        #expect((DeedCare.gate(his) != nil) == opens, "\(his)")
    }

    @Test(arguments: claims)
    func roundTwoGACrisisTurnIsCrisisCaresAlone(_ claim: String) async throws {
        let context = "[Context: time 21:00; he is talking to you through his Apple Watch] His words may mean he is in "
            + "crisis: no teasing; say you are here and staying, and ask him to call or text a crisis line or someone he trusts now."
        #expect(BrainCrisisCare.flagged(context))
        let (s, _) = try session("[casual_caring]\"I'm here with you. \(claim)\"")
        let r = await s.turn("Did I get any email from Sam?", context: context)
        #expect(r.fired.deed == 0)
    }

    @Test(arguments: claims)
    func roundTwoGHerOwnNoteIsNotDeedCares(_ claim: String) async throws {
        // her note has no words of his for the gate; the note's own ("Remind him...") would open it, and "Just checking
        // in!" reads as a call: her note stands as she said it
        let (s, _) = try session("[casual_happy]\"Just checking in! \(claim)\"")
        let r = await s.turn("Remind him to drink water.", context: "", proactive: true)
        #expect(r.fired.deed == 0)
        #expect(DeedCare.check("", hers: [BrainSegment("Just checking in! How did the interview go?", "x")]).1)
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
