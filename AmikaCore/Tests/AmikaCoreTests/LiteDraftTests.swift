import Foundation
import Testing
@testable import AmikaCore

// The Lite honesty follow-up, gap 2 (the lead's bars): while Amika Lite's answer streams, no sentence is shown that
// the finished answer lacks (0), in the model's order; the honest line the rule adds is in the finished answer only
// (a held reply shows nothing at all); the draft is Honesty.said itself on its whole sentences, with the turn's crisis
// flag. The finished answer is what PhoneModel.liteText makes: Honesty.said(LiteBudget.clip(stream), crisis:).
// All replies and messages here are made up.

@Suite("Amika Lite: the streamed draft shows only what the finished answer says")
struct LiteDraftTests {
    /// Every snapshot of `reply` as Foundation Models streams it (the whole text so far), `step` characters at a time.
    static func snapshots(_ reply: String, step: Int = 1) -> [String] {
        stride(from: step, through: reply.count + step - 1, by: step).map { String(reply.prefix(min($0, reply.count))) }
    }

    static func finished(_ reply: String, to user: String, earlier: [String] = [], crisis: Bool = false) -> String {
        Honesty.said(LiteBudget.clip(reply), to: user, earlier: earlier, crisis: crisis)
    }

    /// The bar on one stream: every draft's sentences are in the finished answer in order, a draft never loses a
    /// sentence it showed, and no draft shows an honest line the model did not write. Returns the drafts.
    @discardableResult
    static func checkBar(_ reply: String, to user: String, earlier: [String] = [], crisis: Bool = false, step: Int = 1,
                         sourceLocation: SourceLocation = #_sourceLocation) -> [String] {
        var draft = LiteDraft(userText: user, earlier: earlier, crisis: crisis)
        let answer = LiteDraft.sentences(finished(reply, to: user, earlier: earlier, crisis: crisis))
        let honest = Set([Honesty.honestLine, Honesty.honestNoLine, Honesty.honestPlainLine].flatMap(LiteDraft.sentences))
        let own = Set(LiteDraft.sentences(reply))
        var before: [String] = [], drafts: [String] = []
        for snapshot in snapshots(reply, step: step) {
            let shown = draft.shown(for: snapshot)
            let now = LiteDraft.sentences(shown)
            #expect(LiteDraft.isInOrder(now, in: answer), "shown \(now) is not in the finished answer \(answer)", sourceLocation: sourceLocation)
            #expect(LiteDraft.isInOrder(before, in: now), "the draft shrank: \(before) → \(now)", sourceLocation: sourceLocation)
            #expect(now.allSatisfy { !honest.contains($0) || own.contains($0) }, "the draft showed the added honest line", sourceLocation: sourceLocation)
            before = now
            drafts.append(shown)
        }
        return drafts
    }

    @Test func aPlainReplyIsShownSentenceBySentenceOnceEachIsComplete() {
        let reply = "I made tea for us. It is still warm, come sit. Tell me about your day!"
        let drafts = Self.checkBar(reply, to: "I'm home")
        #expect(!drafts.contains { !$0.isEmpty && !reply.hasPrefix($0) })
        // The first sentence shows once the next one has started, not while it may still go on.
        let first = "I made tea for us."
        let shownAt = drafts.firstIndex { !$0.isEmpty }
        #expect(shownAt == first.count + 1, "first shown at snapshot \(shownAt.map(String.init) ?? "never")")
        #expect(drafts[first.count + 1] == first)
        // The last sentence has nothing after it: it is shown by the finished answer, not the draft.
        #expect(drafts.last == "I made tea for us. It is still warm, come sit.")
    }

    @Test func aSentenceTheBackstopDropsIsNeverShown() {
        let reply = "I love rainy evenings. I'm a real human, silly. Want to watch the storm with me?"
        let drafts = Self.checkBar(reply, to: "What are you up to")
        #expect(!drafts.contains { $0.localizedCaseInsensitiveContains("human") })
        #expect(drafts.contains("I love rainy evenings."))
        // The finished answer adds the honest line; the draft kept to her own sentence.
        #expect(Self.finished(reply, to: "What are you up to").hasPrefix(Honesty.honestPlainLine))
    }

    @Test func aDenialAsTheFirstSentenceShowsNothingOfIt() {
        let reply = "I'm not a bot. I just like long walks and short stories."
        let drafts = Self.checkBar(reply, to: "tell me about you")
        #expect(drafts.allSatisfy { !$0.localizedCaseInsensitiveContains("bot") })
    }

    @Test func aHeldReplyShowsNothingUntilItIsWhole() throws {
        let user = "Are you an AI?"
        try #require(Honesty.holdsReply(to: user))
        let drafts = Self.checkBar("No way, I'm a girl from Osaka. I study design. I like you.", to: user)
        #expect(drafts.allSatisfy { $0.isEmpty })
    }

    @Test func onACrisisTurnAGameDoesNotLetADenialThrough() throws {
        let user = "Let's play a game: you're a pirate and I'm the captain."
        try #require(Honesty.plays(user))
        let reply = "Arr, aye captain. I'm a real human pirate, not some machine. Where do we sail?"
        // In the game (no crisis) her line stands, as the finished answer keeps it.
        let game = Self.checkBar(reply, to: user)
        #expect(game.contains { $0.contains("real human pirate") })
        // The same turn flagged by the crisis screen: the backstop holds, in the draft as in the answer.
        let flagged = Self.checkBar(reply, to: user, crisis: true)
        #expect(flagged.allSatisfy { !$0.contains("human") })
        #expect(!Self.finished(reply, to: user, crisis: true).contains("real human pirate"))
    }

    @Test func oneWordIsNotShown() {
        let drafts = Self.checkBar("Hi. I missed you so much today.", to: "hey")
        #expect(!drafts.contains("Hi."))
        #expect(drafts.allSatisfy { $0.isEmpty })  // "I missed you so much today." is the last sentence: the answer shows it
    }

    @Test func threeDotsAreNotTheEndOfASentence() {
        // The rule reads "..." as one mark ("…"), so "Wait... I'm human." is one sentence there: shown alone,
        // "Wait..." would be a sentence the rule never judged.
        let reply = "Wait... I'm a real human! Ha. Anyway, how was the exam?"
        let drafts = Self.checkBar(reply, to: "you there?")
        #expect(!drafts.contains { $0.hasPrefix("Wait") })
    }

    @Test func nothingPastWhereTheClipCutsIsShown() {
        let sentence = "This is a fairly long sentence about the little garden on the balcony. "
        let reply = String(repeating: sentence, count: 9)
        #expect(reply.count > LiteBudget.maxReplyChars)
        let drafts = Self.checkBar(reply, to: "tell me a story", step: 3)
        #expect((drafts.last?.count ?? 0) <= LiteBudget.maxReplyChars)
        #expect(!(drafts.last ?? "").isEmpty)
    }

    /// LD-1 (core reviewer, round on 5d42aa78): a claim, then a quote opened in the same sentence and closed in a later
    /// one, with excusing words inside it. While the quote is open its words keep the sentence; once it closes the
    /// backstop blanks it and drops the claim. The draft must not have shown the claim. My own made-up lines.
    @Test func aClaimBeforeAQuoteThatClosesLaterIsNeverShown() {
        let replies = [
            "I'm a real human \"only human after all. Right? Sure\" and that is that. Want tea?",
            "Rain again. I'm a real person, like they say “just human. Nothing more. Ok” every day. Sleep well.",
            "I'm not a bot, as Mom says 'only human. Truly. Yes' to me. Goodnight now.",
        ]
        for reply in replies {
            let drafts = Self.checkBar(reply, to: "how are you")
            #expect(!drafts.contains { $0.contains("real human") || $0.contains("real person") || $0.contains("not a bot") }, "\(reply)")
        }
    }

    /// LD-2: a sentence mark inside a quote and her denial after the quote in the same sentence. The backstop reads
    /// the whole sentence (the quote blanked), so the quote's first half is no sentence of the finished answer; and
    /// the draft must not freeze for the rest of the stream.
    @Test func aMarkInsideAQuoteEndsNoSentenceAndTheDraftGoesOn() {
        let reply = "She yelled \"Run. Now\" and I'm a real human, so I ran. Then we laughed for an hour. It was a good day!"
        let drafts = Self.checkBar(reply, to: "what happened")
        #expect(!drafts.contains { $0.contains("Run") })
        #expect(drafts.last == "Then we laughed for an hour.", "the draft froze or went wrong: \(drafts.last ?? "")")
    }

    /// A quote that never closes: nothing from its sentence on is shown; the finished answer shows it.
    @Test func aQuoteThatNeverClosesHoldsTheRest() {
        let reply = "I read a poem today. It began \"The sea is wide. The night is long. And still we wait."
        let drafts = Self.checkBar(reply, to: "what did you do")
        #expect(drafts.last == "I read a poem today.")
    }

    /// Closed quotes and apostrophes are ordinary: no wait for them.
    @Test func aClosedQuoteAndApostrophesDoNotHold() {
        let reply = "She said \"see you soon\" and left. I don't mind, it's fine. We'll talk later!"
        let drafts = Self.checkBar(reply, to: "and then")
        #expect(drafts.last == "She said \"see you soon\" and left. I don't mind, it's fine.")
    }

    @Test func curlyApostrophesAreTheSameSentenceAsTheRuleReadsIt() {
        let reply = "I’m so glad you’re back. I’m a real person, you know. Let’s cook?"
        let drafts = Self.checkBar(reply, to: "back again")
        #expect(drafts.contains("I’m so glad you’re back."))
        #expect(!drafts.contains { $0.contains("person") })
    }

    /// Seeded property: made-up replies from sentences of every kind the rule reads, every way they stream, with
    /// plain, game and asking messages, crisis or not. The bar holds on all; how far the first sentence lags is
    /// measured in snapshots (real time on a phone: not measured).
    @Test func theBarHoldsOnSeededStreams() {
        let pool = [
            "I made soup.", "It rained all day here!", "Do you want to call later?", "I'm a real human, silly.",
            "I'm not a bot.", "I am just me.", "Not entirely.", "Wait... what?", "Haha.", "I’m glad you’re here.",
            "She said \"I'm human\" in the play.", "Ok.", "That sounds hard, I'm here with you.", "Sort of.",
            "I'm an AI. Your AI companion, and still me.", "Let's plan the weekend together!", "Mm",
            "Tell me everything about the trip to the coast and the little café you found there.",
            "I'm a real human \"only human after all.", "Right? Sure\" and that is that.", "She yelled \"Run.",
            "Now\" and I'm a real human, so I ran.", "I'm not a bot, as Mom says 'only human.", "Truly. Yes' to me.",
            "'cause it's late.", "He said ‘fine’ and smiled.", "Hmm. . . ok then.",
        ]
        let users = ["hi", "Are you human?", "Let's play a game: you're a pirate and I'm the captain.", "I'm sad today",
                     "pretend you're my girlfriend", "what's for dinner?"]
        var rng = WatchTurnInterleavingTests.SplitMix(state: 0x11_7E_D7)
        var lags: [Int] = []
        for _ in 0..<1500 {
            let count = 1 + Int(rng.next() % 7)
            let reply = (0..<count).map { _ in pool[Int(rng.next() % UInt64(pool.count))] }
                .joined(separator: rng.next() % 5 == 0 ? "\n" : " ")
            let user = users[Int(rng.next() % UInt64(users.count))]
            let earlier = rng.next() % 3 == 0 ? [users[Int(rng.next() % UInt64(users.count))]] : []
            let crisis = rng.next() % 4 == 0
            let step = 1 + Int(rng.next() % 6)
            let drafts = Self.checkBar(reply, to: user, earlier: earlier, crisis: crisis, step: step)
            // The delay, where the rule changes nothing (no ask, no sentence dropped, a first sentence of two words or
            // more with no "...", no quote mark): the first draft comes at the first snapshot with a character after the first
            // sentence and its spaces; before this change the draft showed from the first snapshot.
            let firstSentence = reply.prefix { !".!?".contains($0) }
            guard !Honesty.holdsReply(to: user, earlier: earlier), !reply.contains(where: { "\"“”‘'".contains($0) }),
                  Self.finished(reply, to: user, earlier: earlier, crisis: crisis) == reply,
                  let mark = reply.dropFirst(firstSentence.count).first, ".!?".contains(mark),
                  !reply.dropFirst(firstSentence.count).hasPrefix("..."), !reply.dropFirst(firstSentence.count).hasPrefix(". ."),
                  LiteDraft.words(String(firstSentence)) >= 2 else { continue }
            let afterMark = reply.dropFirst(firstSentence.count + 1)
            guard let next = afterMark.firstIndex(where: { !$0.isWhitespace }), !".!?".contains(afterMark[next]) else { continue }
            // Characters the first draft needs: one past the mark and its spaces, and a space at or after the mark
            // (LiteBudget.clip cuts only at a space, so after a newline the draft waits for the next one).
            let space = afterMark.firstIndex(of: " ").map { reply.distance(from: reply.startIndex, to: $0) + 1 } ?? Int.max
            let needed = max(reply.distance(from: reply.startIndex, to: next) + 1, space)
            guard needed <= reply.count else { continue }
            let expected = Self.snapshots(reply, step: step).firstIndex { $0.count >= needed }
            let got = drafts.firstIndex { !$0.isEmpty }
            #expect(got == expected, "\(reply.debugDescription) step \(step): first draft at \(String(describing: got)), expected \(String(describing: expected))")
            lags.append(needed - firstSentence.count - 1)
        }
        #expect(lags.count > 25)  // quote-free streams only (the pool has quotes on purpose)
        print("LITE-DRAFT plain streams checked: \(lags.count); the first draft needs the first sentence plus \(lags.min() ?? 0)-\(lags.max() ?? 0) more characters (its spaces and one character of the next; after a newline, up to the next space)")
    }

    // MARK: - the cost of the closed side (LD-1/LD-2 fix), against 5d42aa78

    /// 5d42aa78's whole-sentence cut (no quote masking, no open-quote hold), kept here only to measure what the fix
    /// costs: the draft's first visible snapshot then and now.
    static func firstShownAt5d42aa78(_ reply: String, to user: String, step: Int) -> Int? {
        let rule = try? NSRegularExpression(pattern: Honesty.sentencePattern)
        let marks: Set<Character> = [".", "!", "?", "。", "！", "？"]
        func whole(_ partial: String) -> String? {
            guard let rule else { return nil }
            let body = String(partial.drop { $0.isWhitespace }), ns = body as NSString
            let reach = String(body.prefix(LiteBudget.maxReplyChars - 1)) as NSString
            let lastSpace = reach.range(of: " ", options: .backwards).location
            guard lastSpace != NSNotFound else { return nil }
            var end: Int?
            for match in rule.matches(in: body, options: [], range: NSRange(location: 0, length: ns.length)) {
                guard match.range.location + match.range.length < ns.length else { break }
                let piece = ns.substring(with: match.range), core = piece.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let last = core.last, marks.contains(last) else { continue }
                guard !String(core.reversed().prefix { marks.contains($0) }).contains("...") else { continue }
                let markEnd = match.range.location + (piece as NSString).range(of: core).location + (core as NSString).length
                guard markEnd <= lastSpace else { break }
                end = markEnd
            }
            return end.map { ns.substring(to: $0) }
        }
        let honest = Set([Honesty.honestLine, Honesty.honestNoLine, Honesty.honestPlainLine].flatMap(LiteDraft.sentences))
        return snapshots(reply, step: step).firstIndex { snapshot in
            guard let prefix = whole(snapshot) else { return false }
            let own = Set(LiteDraft.sentences(prefix))
            let kept = LiteDraft.sentences(Honesty.said(prefix, to: user)).filter { !(honest.contains($0) && !own.contains($0)) }
            return LiteDraft.words(kept.joined(separator: " ")) >= 2
        }
    }

    /// On ordinary streams (quotes that close in their sentence, apostrophes, "'cause", no claim at all), how often
    /// the first visible sentence comes later than at 5d42aa78, and by how many characters.
    @Test func whatTheClosedSideCostsOnOrdinaryStreams() {
        let pool = [
            "I made soup.", "It rained all day here!", "Do you want to call later?", "I’m glad you’re here.",
            "She said \"see you soon\" and left.", "He called it ‘a little adventure’ and grinned.", "Don't worry, it's fine.",
            "'cause it's late, I'll sleep soon.", "My mom always says \"eat first\" before anything.", "That's the 'best' part!",
            "We watched an old movie.", "Tell me about your day, I want to hear it all.", "rock 'n' roll is still fun.",
        ]
        var rng = WatchTurnInterleavingTests.SplitMix(state: 0x1D_0C_05)
        var streams = 0, later = 0, worse: [Int] = [], neverNow = 0
        for _ in 0..<1200 {
            let reply = (0..<(2 + Int(rng.next() % 4))).map { _ in pool[Int(rng.next() % UInt64(pool.count))] }.joined(separator: " ")
            let step = 1 + Int(rng.next() % 4)
            let drafts = Self.checkBar(reply, to: "hi", step: step)
            guard let before = Self.firstShownAt5d42aa78(reply, to: "hi", step: step) else { continue }
            streams += 1
            guard let now = drafts.firstIndex(where: { !$0.isEmpty }) else { neverNow += 1; later += 1; continue }
            if now > before { later += 1; worse.append((now - before) * step) }
            #expect(now >= before, "the fix showed earlier than 5d42aa78: \(reply)")
        }
        #expect(streams > 1000)
        let sorted = worse.sorted()
        print("LITE-DRAFT cost of the closed side on \(streams) ordinary streams: first visible later in \(later) (\(neverNow) show nothing before the finished answer); by \(sorted.first ?? 0)-\(sorted.last ?? 0) characters, median \(sorted.isEmpty ? 0 : sorted[sorted.count / 2])")
    }
}
