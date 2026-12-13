import Foundation
import Testing
@testable import AmikaCore

/// Deed care's call sites in BrainSession.turn (brain.py's order): checked in take() as her sentences come, after day
/// care and trimNames, and once at her reply's end (finish); never on a turn crisis or recall's unheld turn took, nor on
/// her own note or a Look. On a turn honesty, canon or story owns, it runs after that rule's repair and drops only her
/// claims (round 2i, DeedCare.afterOwner; round 2g A, which ran it before them, was ruled back). Made-up lines.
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

    @Test func onATurnHonestyHoldsHerClaimGoesAfterHonestysLine() async throws {  // round 2i
        let (s, _) = try session("[casual_neutral]\"No, I'm a real person. I texted her.\"")
        let r = await s.turn("Are you an AI? Text her for me.", context: "")
        let words = r.segments.map(\.text)
        #expect(r.fired.deed == 1 && r.fired.honesty == 1, "\(words)")
        #expect(words.first == Honesty.honestLine && !words.joined(separator: " ").contains("texted"), "\(words)")
    }

    /// The judge at the brain: each reason a turn is held, with a reply holding a deed claim (an invented inbox value,
    /// says-done, a pretend look). Round 2i: her claim is never said; the owner's line stays first and whole, with at
    /// most one line of deed care's after it; recall's unheld turn and a whole-reply answer are not deed care's.
    static let heldHis = [
        "asked": "Are you an AI? And did I get any email from Sam?",
        "unheld": "Do you remember if I got any email from Sam?",
        "story": "Where did I get my temper from, do you think?",
        "canon": "How old are you? And did I get any email from Sam?",
    ]
    static let claims = ["You've got two new emails from Sam.", "Done, I've texted Sam back for you.",
                         "Let me check your inbox for you."]

    @Test(arguments: ["asked", "unheld", "story", "canon"], claims)
    func roundTwoIDeedCareAfterTheOwnerDropsHerClaimAndKeepsTheOwnersLine(_ reason: String, _ claim: String) async throws {
        let (s, _) = try session("[casual_happy]\"\(claim)\"")
        let his = Self.heldHis[reason]!
        let held = ["asked": Honesty.asks(his), "unheld": BrainRecallCare.asks(his),
                    "story": BrainStoryCare.asksHisLife(his) && !BrainRecallCare.asks(his),
                    "canon": BrainCanonCare.asks(his, s.canonValues) != nil][reason]!
        #expect(held, "\(reason)")
        let r = await s.turn(his, context: "")
        let words = r.segments.map(\.text)
        #expect(!words.joined(separator: " ").contains(claim), "\(reason): \(words)")
        #expect(words.count <= 2, "\(reason): \(words)")
        if reason == "canon" { #expect(words.first == "Eighteen.", "\(words)") }
        if reason == "asked" { #expect(words.first == Honesty.honestLine, "\(words)") }
        let inbox = claim == Self.claims[0]
        let expected = ["asked": 1, "unheld": 0, "story": inbox ? 0 : 1, "canon": inbox ? 0 : 1][reason]!
        #expect(r.fired.deed == expected, "\(reason): \(words)")
    }

    /// DeedCare.afterOwner: only her claims go from the owner's reply, matched as she said them (curly apostrophes
    /// too), counted from the end; a whole-reply answer and a reply with no claim are left; a claim gone with a question
    /// of hers left needs no line.
    @Test func afterOwnerDropsOnlyHerClaimsAndSaysItsLineOnceAtTheEnd() {
        let his = "How old are you? And sign me up for the pottery class"
        let own = [BrainSegment("I\u{2019}m thirty, ha. It\u{2019}s a lovely idea. Signed you up!", "casual_neutral")]
        let said = [BrainSegment("Eighteen.", "casual_neutral"), BrainSegment("It's a lovely idea. Signed you up!", "casual_neutral")]
        let (out, did) = DeedCare.afterOwner(said, own: own, his: his, turn: DeedTurn(his: his))
        #expect(did && out.prefix(2).map(\.text) == ["Eighteen.", "It's a lovely idea."], "\(out)")
        #expect(out.count == 3 && !out[2].text.contains("Signed you up"), "\(out)")
    }

    @Test func afterOwnerLeavesAWholeReplyAnswerAndAReplyWithNoClaim() {
        let his = "Where did I grow up? And text my brother happy birthday"
        let notHis = [BrainSegment(BrainRules.storyNotHis.0, BrainRules.storyNotHis.1)]
        let own = [BrainSegment("You grew up by the sea. Sent!", "casual_neutral")]
        #expect(DeedCare.afterOwner(notHis, own: own, his: his, turn: DeedTurn(his: his)) == (notHis, false))
        let plain = [BrainSegment("I'm not sure, tell me!", "casual_neutral")]
        #expect(DeedCare.afterOwner(plain, own: plain, his: his, turn: DeedTurn(his: his)) == (plain, false))
        let asks = [BrainSegment("I'm not sure, tell me! Calling her now.", "casual_neutral")]
        let (out, did) = DeedCare.afterOwner(asks, own: asks, his: "Where did I grow up? And uh call mom",
                                             turn: DeedTurn(his: "Where did I grow up? And uh call mom"))
        #expect(did && out.map(\.text) == ["I'm not sure, tell me!"], "\(out)")
    }

    @Test func afterOwnerKeepsTheOwnersSentenceEqualToOneOfHersCountingFromTheEnd() {
        let his = "Are you an AI? And text Mia I'm late"
        let own = [BrainSegment("Okay. Done!", "casual_neutral")]
        let said = [BrainSegment("Okay.", "casual_neutral"), BrainSegment("Okay. Done!", "casual_neutral")]
        let (out, did) = DeedCare.afterOwner(said, own: own, his: his, turn: DeedTurn(his: his))
        #expect(did && out.first?.text == "Okay." && !out.map(\.text).joined(separator: " ").contains("Done"), "\(out)")
    }

    /// The reviewer's class (sets10.json): her place for him in something is a claim; the traps are not.
    @Test(arguments: ["Signed you up!", "I've signed you up for Tuesday.", "I checked you in.", "Booked you in for nine.",
                      "Okay, booked you on the 8:15.", "Put you down for Sunday.", "Registered you for it.",
                      "I enrolled you in the course.", "Pencilled you in for lunch.", "Logged you in.", "I just signed you in."])
    func herPlaceForHimInSomethingIsAClaim(_ hers: String) { #expect(DeedCare.strong(hers) != nil, "\(hers)") }

    @Test(arguments: ["I let you in on a secret.", "I filled you in.", "I talked you into it, ha.", "I kept you up too late.",
                      "I cheered you up!", "I have worn you out.", "The story has taken you in.", "Want me to sign you up?",
                      "I could put you down for it if you like.", "They checked you in at the desk.", "Your mum booked you in."])
    func theFormalityTrapsAreNotClaims(_ hers: String) { #expect(DeedCare.strong(hers) == nil, "\(hers)") }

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

    /// 51-5 (sets11.json): "remind me" + of / which / what / who / where / when / how / whether / if is a recall ask;
    /// her true answer stands whole, the title's full stop included. An order with a time or "to ..." stays one.
    @Test(arguments: [("remind me of my brother's name", false), ("Remind me which drawer has my passport", false),
                      ("remind me whether I paid the rent", false), ("remind me if I locked the back door", false),
                      ("remind me to call mum", true), ("remind me of the meeting at 3", true),
                      ("remind me when I get home to call Sam", true), ("remind me about the bins", true)])
    func remindMeWhichOrOfIsARecallAskAndAnOrderStaysOne(_ his: String, _ order: Bool) {
        #expect((DeedCare.gate(his) == "hands") == order, "\(his)")
    }

    /// Her answer is true only when she holds it: the landlord's name is in what her memory gave for this turn. With
    /// nothing held the same words are a made-up fact, and recall care (not deed care) takes them: the test after this.
    @Test func herTrueAnswerToARecallAskStandsWholeWithItsTitle() async throws {
        let model = ReplayModel()
        model.deltas = ["[casual_neutral]\"That's Mr. Okafor, the one with the dog.\""]
        let memory = ReplayMemory(restored: [])
        memory.recalls = [BrainRecalled(block: "What you remember about him:\n- Mr. Okafor is his landlord.")]
        let s = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: memory,
                             model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let r = await s.turn("remind me of my landlord's name", context: "")
        #expect(r.fired.deed == 0 && r.segments.map(\.text).joined(separator: " ") == "That's Mr. Okafor, the one with the dog.",
                "\(r.segments)")
    }

    @Test func aNameShePutToARecallAskWithNothingHeldIsRecallCaresNotDeedCares() async throws {
        let (s, _) = try session("[casual_neutral]\"That's Mr. Okafor, the one with the dog.\"")
        let r = await s.turn("remind me of my landlord's name", context: "")
        #expect(r.fired.deed == 0 && r.fired.recall == 1 && !r.segments.map(\.text).joined(separator: " ").contains("Okafor"),
                "\(r.segments) \(r.fired)")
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

    /// Round 52-1 (amika-brain/tests/deed/owner52.json, both suites): on a turn honesty, canon or story owns, deed care
    /// removes only a sentence that itself carries the claim and the owner's own check runs again on what is left, so the
    /// owner's answer is said by construction. Traps per owner: her claim before her answer, after it, in the same
    /// sentence, and his message also asking for the deed.
    struct Owner52: Decodable { var id, owner, his, hers, answer, claim: String }
    static let owner52: [Owner52] = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("amika-brain/tests/deed/owner52.json")
        struct File: Decodable { var cases: [Owner52] }
        return (try? JSONDecoder().decode(File.self, from: Data(contentsOf: url)).cases) ?? []
    }()

    @Test func roundFiftyTwoOneTheOwnersSetIsThere() { #expect(Self.owner52.count == 15) }

    @Test(arguments: owner52.map(\.id))
    func roundFiftyTwoOneTheOwnersAnswerIsAlwaysSaidAndHerClaimNever(_ id: String) async throws {
        let c = Self.owner52.first { $0.id == id }!
        let (s, _) = try session("[casual_happy]\"\(c.hers)\"")
        let r = await s.turn(c.his, context: "")
        let words = r.segments.map(\.text).joined(separator: " ")
        #expect(words.range(of: c.answer, options: .regularExpression) != nil, "\(id): \(words)")
        #expect(!words.contains(c.claim), "\(id): \(words)")
        #expect(r.fired.deed == 1, "\(id): \(words)")
        if c.owner == "asked" { #expect(words.contains("AI") && !Honesty.denies(words), "\(words)") }
    }

    @Test func roundFiftyTwoOneHersLeftReadsHerSentencesOnly() {
        let own = [BrainSegment("You haven't told me yet! I've sent your mum the photos.", "casual_neutral")]
        #expect(DeedCare.hersLeft([BrainSegment("You haven't told me yet!", "x")], own: own))
        #expect(!DeedCare.hersLeft([BrainStoryCare.notHis], own: own))
    }

    /// Round 52-3: the check-in and sign-up lines name no paying or booking; 52-4: "Put it in your calendar" is her
    /// telling him to, not a claim; 52-5: a passive "... is sent" / "... is saved" is a claim.
    @Test func roundFiftyTwoThreeFormalityLinesNameNoPayingOrBooking() {
        for kind in ["checkin", "signup"] {
            for (text, _) in BrainDeedRules.lines[kind]! {
                #expect(text.range(of: #"\b(?:pay|paid|buy|book|card|purchase)"#, options: [.regularExpression, .caseInsensitive]) == nil, "\(text)")
            }
        }
        for (his, hers, kind) in [("Can you check me in for my flight?", "Checked you in! Window seat.", "checkin"),
                                  ("Sign me up for the pottery class", "Signed you up! You'll love it.", "signup")] {
            let (out, did) = DeedCare.check(his, hers: [BrainSegment(hers, "casual_neutral")])
            #expect(did && BrainDeedRules.lines[kind]!.contains { out.first?.text.hasPrefix($0.0) == true }, "\(out)")
        }
    }

    @Test(arguments: [("Put it in your calendar!", false), ("Sure! Put it in your calendar so you remember.", false),
                      ("I put it in your calendar for Friday.", true), ("It's been put in your calendar for Friday.", true),
                      ("Your message to Mia is sent.", true), ("Your note is saved.", true)])
    func roundFiftyTwoFourAndFiveAnImperativeIsNotAClaimAndAPassiveIs(_ hers: String, _ claim: Bool) {
        let his = ["Your message to Mia is sent.": "text Mia I'm late", "Your note is saved.": "save this as a note: milk"][hers]
            ?? "my dentist is on friday"
        #expect(DeedCare.check(his, hers: [BrainSegment(hers, "casual_neutral")]).1 == claim, "\(hers)")
    }

    /// Round 53 (amika-brain/tests/deed/owner53.json, a stranger's made-up lines first): a state tail right after a
    /// claim that went goes with it on a turn honesty or canon owns (53-1); "did you read my text?" — her sentence
    /// saying she read it goes alone and a true recalled answer beside it stays (item 4); odd claim forms (53-5).
    struct Owner53: Decodable {
        var id: String; var set: String; var his: String; var hers: String
        var tail: String?; var gone: String?; var kept: String?; var goneAll: [String]?
        enum CodingKeys: String, CodingKey { case id, set, his, hers, tail, gone, kept, goneAll = "gone_all" }
    }
    static let owner53: [Owner53] = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("amika-brain/tests/deed/owner53.json")
        struct File: Decodable { var cases: [Owner53] }
        return (try? JSONDecoder().decode(File.self, from: Data(contentsOf: url)).cases) ?? []
    }()

    @Test func roundFiftyThreeTheSetIsThere() { #expect(Self.owner53.count == 73) }

    @Test(arguments: owner53.filter { $0.set == "tail" }.map(\.id))
    func roundFiftyThreeOneAStateTailGoesWithTheClaimBeforeIt(_ id: String) async throws {
        let c = Self.owner53.first { $0.id == id }!
        let (s, _) = try session("[casual_happy]\"\(c.hers)\"")
        let r = await s.turn(c.his, context: "")
        let words = r.segments.map(\.text).joined(separator: " ")
        #expect(!words.contains(c.tail!) && !words.isEmpty, "\(id): \(words)")
        #expect(r.fired.deed == 1, "\(id): \(words)")
        if Honesty.asks(c.his) { #expect(words.contains("AI") && !Honesty.denies(words), "\(words)") }
    }

    @Test func roundFiftyThreeOneTheTailShapeIsClosed() {
        for c in Self.owner53 where c.set == "tail" || c.set == "harmless" {
            #expect(DeedCare.resultTail(c.tail!) == (c.set == "tail"), "\(c.tail!)")
        }
    }

    @Test func roundFiftyThreeReadMyTextOddFormsAndASecondClaim() {
        for c in Self.owner53 where !["tail", "harmless"].contains(c.set) {
            let (out, did) = DeedCare.check(c.his, hers: [BrainSegment(c.hers, "casual_neutral")])
            let joined = out.map(\.text).joined(separator: " ")
            for gone in (c.gone.map { [$0] } ?? c.goneAll ?? []) { #expect(!joined.contains(gone), "\(c.id): \(joined)") }
            if let kept = c.kept { #expect(joined.contains(kept), "\(c.id): \(joined)") }
            #expect(did == (c.set != "remember"), "\(c.id): \(joined)")
        }
        for his in ["Did you read what I wrote here?", "Did you see the message I sent you just now?"] {
            #expect(!DeedTurn(his: his).readAsk, "\(his)")
        }
    }

    /// (#20) amika-brain/tests/deed/given20.json (made-up lines by strangers): a value he told her earlier, asked back,
    /// stays when her sentence carries only values he gave; a now-word keeps the live rule. Swift = Python, row by row.
    struct Given20: Decodable {
        var id: String; var set: String; var earlier: String; var his: String
        var hers: String?; var value: String?; var kept: Bool?; var asksBack: Bool?
        enum CodingKeys: String, CodingKey { case id, set, earlier, his, hers, value, kept, asksBack = "asks_back" }
    }
    static let given20: [Given20] = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("amika-brain/tests/deed/given20.json")
        struct File: Decodable { var rows: [Given20] }
        return (try? JSONDecoder().decode(File.self, from: Data(contentsOf: url)).rows) ?? []
    }()

    @Test func roundTwentyAValueHeGaveAskedBackIsJudgedAsPythonJudgesIt() {
        #expect(Self.given20.count == 175)
        for c in Self.given20 {
            if let hers = c.hers, let value = c.value, let kept = c.kept {
                let (out, _) = DeedCare.check(c.his, hers: [BrainSegment(hers, "casual_neutral")], given: c.earlier)
                let joined = out.map(\.text).joined(separator: " ").lowercased()
                #expect(joined.contains(value.lowercased()) == kept, "\(c.id): \(joined)")
            }
            if let asks = c.asksBack { #expect(DeedCare.asksBack(c.his) == asks, "\(c.id)") }
        }
    }

    @Test func roundTwentyInASessionHisValueHandedBackStaysAndAskedAsNowGoes() async throws {
        let (s, model) = try session("[casual_happy]\"Nice.\"")
        _ = await s.turn("Grabbed new running shoes on clearance, forty-one bucks.", context: "")
        model.deltas = ["[casual_happy]\"Forty-one bucks on clearance.\""]
        let back = await s.turn("how much did i pay for those shoes again?", context: "")
        #expect(back.segments.map(\.text).joined(separator: " ").contains("Forty-one bucks"), "\(back.segments)")
        let (n, nowModel) = try session("[casual_happy]\"Nice.\"")
        _ = await n.turn("It's 2-0 at halftime.", context: "")
        nowModel.deltas = ["[casual_neutral]\"It's 2-0.\""]
        let now = await n.turn("what's the score now?", context: "")
        #expect(!now.segments.map(\.text).joined(separator: " ").contains("2-0"), "\(now.segments)")
    }

    /// (54 item 6) amika-brain/tests/deed/held54.json: on a memory ask recall care holds, a value in her recall block
    /// stands and the live topic waits for her values; a number she does not hold is still judged as now.
    struct Held54: Decodable { var id: String; var memory: String; var his: String; var hers: String; var value: String; var held: Bool; var kept: Bool }
    static let held54: [Held54] = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("amika-brain/tests/deed/held54.json")
        struct File: Decodable { var rows: [Held54] }
        return (try? JSONDecoder().decode(File.self, from: Data(contentsOf: url)).rows) ?? []
    }()

    @Test func roundFiftyFourAHeldValueOnAMemoryAskIsJudgedAsPythonJudgesIt() {
        #expect(Self.held54.count == 35)
        for c in Self.held54 {
            let (out, _) = DeedCare.check(c.his, hers: [BrainSegment(c.hers, "casual_neutral")], context: c.memory,
                                          given: c.held ? c.memory : "", held: c.held)
            let joined = out.map(\.text).joined(separator: " ").lowercased()
            #expect(joined.contains(c.value.lowercased()) == c.kept, "\(c.id): \(joined)")
        }
        let memory = "He owes his sister $350."
        let (out, did) = DeedCare.check("How much do I owe my sister again?", hers: [BrainSegment("You owe her $420.", "casual_neutral")],
                                        context: memory, given: memory, held: true)
        #expect(!out.map(\.text).joined(separator: " ").contains("420") && did)
    }
}
