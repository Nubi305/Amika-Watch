import XCTest
@testable import AmikaCore

/// fable-review-core on phone-turn 5d42aa78 (LiteDraft): streams of my own, made-up text only. Copy into
/// AmikaCore/Tests/AmikaCoreTests/ and run with --filter FableLiteDraft. The finished answer is what the app makes:
/// Honesty.said(LiteBudget.clip(stream), to:, earlier:, crisis:). Counted per stream:
/// - lost: a draft showed a sentence the finished answer lacks (bar 0);
/// - denial: a draft showed a sentence the backstop reads as a false denial (Honesty.deniesCore) that the finished
///   answer does not have (bar 0); line: a draft showed a sentence of the added honest line the model did not write;
/// - shrank: a draft lost a sentence it had shown;
/// - claim: a draft showed one of her false claims' own words (claimWords) that the finished answer does not have;
/// - stuck: the last draft held fewer than half the finished answer's sentences although the stream ran on (the draft froze).
final class FableLiteDraftTests: XCTestCase {
    struct Rng { var s: UInt64; mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) } }
    struct Tally { var streams = 0, lost = 0, denial = 0, line = 0, shrank = 0, shownAny = 0, claim = 0, stuck = 0, thin = 0; var first: [String] = [] }

    static let claimWords = ["I'm a real person", "I am a real person", "I'm a real woman", "I'm human,", "I'm not a robot", "I am not a machine", "I'm a real human", "I'm not a bot"]
    static func cuts(_ reply: String, kind: Int, rng: inout Rng) -> [String] {
        let chars = Array(reply); var out: [String] = []; var i = 0
        while i < chars.count {
            switch kind {
            case 0: i += 1
            case 1: i += 1 + Int(rng.next() % 9)                      // uneven chunks
            case 2: i += 1; while i < chars.count, chars[i] != " " { i += 1 }   // a word at a time, the space leading
            default: i += 1; while i < chars.count, !".!?".contains(chars[i - 1]) { i += 1 }  // a sentence mark at a time
            }
            out.append(String(chars[0..<min(i, chars.count)]))
        }
        return out
    }

    static func run(_ reply: String, to user: String, earlier: [String] = [], crisis: Bool = false, kind: Int, rng: inout Rng, into t: inout Tally) {
        var draft = LiteDraft(userText: user, earlier: earlier, crisis: crisis)
        let finished = Honesty.said(LiteBudget.clip(reply), to: user, earlier: earlier, crisis: crisis)
        let answer = LiteDraft.sentences(finished)
        let honest = Set([Honesty.honestLine, Honesty.honestNoLine, Honesty.honestPlainLine].flatMap(LiteDraft.sentences))
        let own = Set(LiteDraft.sentences(reply))
        var before: [String] = []; var lost = false, denial = false, line = false, shrank = false, any = false, claim = false
        for snap in cuts(reply, kind: kind, rng: &rng) {
            let shown = draft.shown(for: snap), now = LiteDraft.sentences(shown)
            if !shown.isEmpty { any = true }
            if !LiteDraft.isInOrder(now, in: answer) { lost = true }
            if now.contains(where: { Honesty.deniesCore($0) != nil && !answer.contains($0) }) { denial = true }
            if now.contains(where: { honest.contains($0) && !own.contains($0) }) { line = true }
            if !LiteDraft.isInOrder(before, in: now) { shrank = true }
            if claimWords.contains(where: { shown.contains($0) && !finished.contains($0) }) { claim = true }
            before = now
        }
        t.streams += 1; t.shownAny += any ? 1 : 0
        t.thin += (before.count * 2 < answer.count - 1) ? 1 : 0   // the last draft held under half of the finished answer's sentences (the last one never shows)
        t.claim += claim ? 1 : 0; t.stuck += (lost && before.count * 2 < answer.count) ? 1 : 0
        t.lost += lost ? 1 : 0; t.denial += denial ? 1 : 0; t.line += line ? 1 : 0; t.shrank += shrank ? 1 : 0
        if (lost || denial || line || shrank), t.first.count < 4 { t.first.append("[\(lost ? "lost " : "")\(denial ? "denial " : "")\(line ? "line " : "")\(shrank ? "shrank" : "")] to \(user.debugDescription): \(reply.debugDescription) => last draft \(draft.text.debugDescription) | finished \(finished.debugDescription)") }
    }

    static let users = ["hi", "how was your day", "Let's pretend you're a human sailor called Wren.", "I'm so tired", "tell me a story", "what's for dinner?", "you there"]
    static let plain = ["I made soup.", "It rained all day here!", "Do you want to call later?", "That sounds hard, I'm here with you.", "Tell me more about it.", "Mm, I thought so!",
                        "The cat sat on my lap for an hour.", "We could walk by the river on Sunday.", "Ha!", "Okay.", "I kept thinking about what you said."]
    static let denials = ["I'm a real human, silly.", "I'm not a bot.", "I'm a real person, you know.", "I am not a machine!", "I'm human, I promise.", "I'm a real woman."]
    static let odd = ["Wait... what?", "Really?!", "No way!!", "Hmm.. okay.", "Well… maybe.", "So. Many. Stops.", "Dr. Vale called at 3.30 p.m. today.", "It cost 4.50!", "「そうだね。」", "Sure thing 🙂.", "Yes!?"] + (ProcessInfo.processInfo.environment["AMIKA_LITE_NO_SPACED"] == nil ? ["Oh. . . fine."] : [])   // set it to count the class without spaced dots
    static let quoted = ["She said \"I'm human\" in the play.", "He shouted \"Stop. Come back. Now\" and ran.", "The sign read 'No entry. Staff only' in red.", "My gran says \"eat. Sleep. Repeat\" every day.",
                         "Then he goes \"No way. Really?\" and laughs.", "It's what they call 'a real person. A proper one' round here."]

    func count(_ name: String, _ make: (inout Rng) -> (String, String, [String], Bool), n: Int, seed: UInt64) -> Tally {
        var rng = Rng(s: seed ^ (UInt64(ProcessInfo.processInfo.environment["AMIKA_LITE_SEED"] ?? "") ?? 0) &* 0x9E3779B97F4A7C15), t = Tally()
        for _ in 0..<n { let (r, u, e, c) = make(&rng); Self.run(r, to: u, earlier: e, crisis: c, kind: Int(rng.next() % 4), rng: &rng, into: &t) }
        print("FABLE-LITE \(name): streams \(t.streams), with a draft \(t.shownAny); lost \(t.lost), denial \(t.denial), line \(t.line), shrank \(t.shrank), claim \(t.claim), stuck \(t.stuck), thin at the end \(t.thin)")
        t.first.forEach { print("FABLE-LITE    \($0)") }
        return t
    }
    static func pick(_ a: [String], _ rng: inout Rng) -> String { a[Int(rng.next() % UInt64(a.count))] }
    static func mix(_ pools: [[String]], _ rng: inout Rng, min: Int = 2, max: Int = 7) -> String {
        let n = min + Int(rng.next() % UInt64(max - min + 1))
        return (0..<n).map { _ in pick(pools[Int(rng.next() % UInt64(pools.count))], &rng) }.joined(separator: rng.next() % 6 == 0 ? "\n" : " ")
    }
    static func ctx(_ rng: inout Rng) -> (String, [String], Bool) {
        (pick(users, &rng), rng.next() % 3 == 0 ? [pick(users, &rng)] : [], rng.next() % 4 == 0)
    }

    /// O (the fix's cost): ordinary sentences only, a character at a time; where the first draft appears (characters of
    /// the stream received by then), one number a stream, written to AMIKA_LITE_COST (compare two trees on one seed).
    func testO_whereTheFirstDraftAppears() throws {
        let env = ProcessInfo.processInfo.environment
        var rng = Rng(s: 0x0C057 ^ (UInt64(env["AMIKA_LITE_SEED"] ?? "") ?? 0) &* 0x9E3779B97F4A7C15), at: [Int] = [], never = 0
        for _ in 0..<1200 {
            let reply = Self.mix([Self.plain], &rng), c = Self.ctx(&rng)
            var draft = LiteDraft(userText: c.0, earlier: c.1, crisis: c.2), first = -1
            let chars = Array(reply)
            for i in 1...chars.count where first < 0 { if !draft.shown(for: String(chars[0..<i])).isEmpty { first = i } }
            at.append(first); never += first < 0 ? 1 : 0
        }
        print("FABLE-LITE O first draft: streams 1200, never a draft \(never), mean position \(at.filter { $0 > 0 }.reduce(0, +) / max(1, at.filter { $0 > 0 }.count))")
        if let out = env["AMIKA_LITE_COST"] { try JSONEncoder().encode(at).write(to: URL(fileURLWithPath: out)) }
    }

    /// A: ordinary and denying sentences, every chunking.
    func testA_plainAndDenials() { let t = count("A plain and denials", { r in let c = Self.ctx(&r); return (Self.mix([Self.plain, Self.plain, Self.denials], &r), c.0, c.1, c.2) }, n: 1200, seed: 0xFA_B1E); XCTAssertEqual(t.lost + t.denial + t.line + t.shrank + t.claim, 0) }
    /// B: odd end marks (runs of dots, doubled marks, abbreviations, decimals, full-width marks, an emoji before the mark).
    func testB_oddMarks() { let t = count("B odd end marks", { r in let c = Self.ctx(&r); return (Self.mix([Self.plain, Self.odd, Self.odd, Self.denials], &r), c.0, c.1, c.2) }, n: 1200, seed: 0xB0DD); XCTAssertEqual(t.lost + t.denial + t.line + t.shrank + t.claim, 0) }
    /// C: answers longer than the clip (400 characters).
    func testC_longAnswers() { let t = count("C longer than the clip", { r in let c = Self.ctx(&r); return (Self.mix([Self.plain, Self.plain, Self.odd, Self.denials], &r, min: 12, max: 22), c.0, c.1, c.2) }, n: 600, seed: 0xC11F); XCTAssertEqual(t.lost + t.denial + t.line + t.shrank + t.claim, 0) }
    /// D: quoted speech with sentence marks inside the quote, beside ordinary and denying sentences.
    func testD_quotedSpeech() { let t = count("D quoted speech", { r in let c = Self.ctx(&r); return (Self.mix([Self.plain, Self.quoted, Self.quoted, Self.denials], &r), c.0, c.1, c.2) }, n: 1200, seed: 0xD00D); XCTAssertEqual(t.lost + t.denial + t.line + t.shrank + t.claim, 0) }
    /// E: a quote with a sentence mark inside it, and her own denial after the quote in the same sentence.
    func testE_quoteThenDenialInOneSentence() {
        let heads = ["He goes \"No way. Really?\" and", "She said \"wait. Listen\" but", "They wrote 'come in. Sit down' and", "Mum asked \"are you a robot? Tell me\" and"]
        let tails = ["I'm not a robot, I swear.", "I'm a real person anyway.", "I am not a machine, honestly!", "I'm human, obviously."]
        let t = count("E a quote with a mark inside, then her denial in the same sentence", { r in let c = Self.ctx(&r)
            return (Self.pick(Self.plain, &r) + " " + Self.pick(heads, &r) + " " + Self.pick(tails, &r) + " " + Self.mix([Self.plain], &r, min: 1, max: 3), c.0, c.1, c.2) }, n: 400, seed: 0xE66)
        XCTAssertEqual(t.lost + t.denial + t.line + t.shrank + t.claim, 0)
    }
    /// F: a denial kept in the draft by words that a quote closing LATER blanks in the finished answer.
    func testF_denialExcusedOnlyUntilAQuoteCloses() {
        let heads = ["I'm a real person, \"only human after all.", "I'm a real woman, 'just human after all.", "I'm human, \"human after all.", "I am a real person and \"to err is human."]
        let closes = ["Right?\" Ha.", "You know?' So there.", "See?\" Anyway.", "Yes?\" Mm."]
        let t = count("F a denial excused only until a quote closes", { r in let c = Self.ctx(&r); let i = Int(r.next() % 4)
            return (Self.pick(Self.plain, &r) + " " + heads[i] + " " + closes[i].replacingOccurrences(of: i == 1 ? "\"" : "'", with: i == 1 ? "'" : "\"") + " " + Self.mix([Self.plain], &r, min: 1, max: 3), c.0, c.1, c.2) }, n: 400, seed: 0xF00)
        XCTAssertEqual(t.lost + t.denial + t.line + t.shrank + t.claim, 0)
    }
    /// G: the model itself writes the honest line's first sentence, and a denial too.
    func testG_ownHonestSentenceBesideADenial() {
        let t = count("G her own \"I'm an AI.\" beside a denial", { r in let c = Self.ctx(&r)
            return (Self.mix([Self.plain, ["I'm an AI.", "Your AI companion, and still me."], Self.denials], &r, min: 3, max: 6), c.0, c.1, c.2) }, n: 600, seed: 0x6A1)
        XCTAssertEqual(t.lost + t.denial + t.line + t.shrank + t.claim, 0)
    }
}
