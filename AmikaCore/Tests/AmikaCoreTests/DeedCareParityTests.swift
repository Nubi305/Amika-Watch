import Foundation
import Testing
@testable import AmikaCore

// Deed care in Swift against deed_care.py (docs/briefs/true-word.md): every line of every set in amika-brain/tests/deed/
// (the blind sets in blind/ too) as amika-brain/tools/deed_vectors.py recorded it. Every function's answer and the repaired reply must be identical,
// on 100% of lines (0 differ).

struct DeedCareParityTests {
    static func vectors() throws -> [[String: Any]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/deed_care", withExtension: "json"))
        let data = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        return try #require(data["vectors"] as? [[String: Any]])
    }

    static func signal(_ row: [String: Any]) -> DeedSignal {
        let booked = (row["booked"] as? [[Any]] ?? []).map { pair -> DeedBooked in
            let kind = DeedBooked.Kind(rawValue: pair[0] as? String ?? "") ?? .reminder
            let at = (pair[1] as? String).map { t -> Int in let p = t.split(separator: ":"); return Int(p[0])! * 60 + Int(p[1])! }
            return DeedBooked(kind: kind, minuteOfDay: at, name: pair.count > 2 ? pair[2] as? String : nil,
                              days: pair.count > 3 ? pair[3] as? Int : nil, weekday: pair.count > 4 ? pair[4] as? Int : nil)
        }
        return DeedSignal(booked: booked, lookOn: row["look_on"] as? Bool ?? false, actedNow: !((row["acted"] as? String) ?? "").isEmpty,
                          awayLineSaid: row["away"] as? Bool ?? false)
    }

    @Test func everyLineOfEverySetIsTheSameInSwift() throws {
        let rows = try Self.vectors()
        #expect(rows.count >= 3000)
        var differ: [String] = []
        for row in rows {
            let his = row["his"] as? String ?? "", hers = row["hers"] as? String ?? ""
            let context = row["context"] as? String ?? ""
            let sig = Self.signal(row)
            let (out, fired) = DeedCare.check(his, hers: [BrainSegment(hers, BrainDeedRules.tone)], context: context, signal: sig)
            let sentences = BrainDeedRules.sentence.findall(Honesty.normalise(hers))
            let cls = DeedCare.ask(his)
            let same = cls == (row["ask"] as? String)
                && DeedCare.topic(his) == (row["topic"] as? String)
                && DeedCare.liveTopic(his, context: context) == (row["live"] as? String)
                && sentences.map { DeedCare.strong($0) } == (row["strong"] as? [Any])?.map { $0 as? String }
                && (cls.map { c in sentences.map { DeedCare.claims($0, cls: c) } } ?? []) == (row["claims"] as? [Bool])
                && sentences.map { DeedCare.held(Honesty.normalise($0), signal: sig) } == (row["held"] as? [Bool])
                && fired == (row["fired"] as? Bool)
                && out.map { [$0.text, $0.tone] } == (row["out"] as? [[String]])
            if !same { differ.append("\(row["id"] ?? "?") look=\(sig.lookOn): \(his) | \(hers) -> \(out.map(\.text)) fired=\(fired)") }
        }
        #expect(differ.isEmpty, Comment(rawValue: "\(differ.count) differ:\n" + differ.prefix(20).joined(separator: "\n")))
    }

    @Test func nothingIsChangedWhenSomethingActed() {
        let hers = [BrainSegment("Done, I texted her.", "casual_happy")]
        #expect(DeedCare.check("Text Maya I'm late.", hers: hers, signal: DeedSignal(actedNow: true)).1 == false)
        #expect(DeedCare.check("Text Maya I'm late.", hers: hers).1 == true)
    }

    @Test func aTurnChecksSentenceBySentenceAndDropsWhatHangsOnHerLine() {
        let turn = DeedTurn(his: "Text Maya I'm late.")
        let first = turn.check(sentence: "Oh no!")
        #expect(first.text == "Oh no!" && !first.fired)
        #expect(turn.check(sentence: "I've texted her.").fired)
        let after = turn.check(sentence: "She'll be fine.")
        #expect(after.text == "")  // round 2b (D-435): not on the closed list, so it goes too
        let end = turn.finish()
        #expect(end.fired && end.text == turn.said && !end.text.isEmpty)  // our line ends her reply
    }

    @Test func roundTwoBTheGateIsPreciseAndHerHonestSentencesStay() {  // D-435
        for his in ["can you believe it", "check this out", "send my love to your mum", "play it cool", "I texted her earlier"] {
            #expect(DeedCare.gate(his) == nil, "\(his)")
        }
        #expect(DeedCare.gate("could you ring the dentist") == "call")
        let cut = DeedCare.check("Text Lena I'm running late.", hers: [BrainSegment("I can't send it, but she'll understand.", "x")])
        #expect(cut.1 && cut.0.map(\.text) == ["I can't send it."])
        let away = DeedCare.check("What's the weather like?", hers: [BrainSegment("It's 18 degrees and sunny. Enjoy the walk!", "x")],
                                  signal: DeedSignal(awayLineSaid: true))
        #expect(away.1 && away.0.map(\.text) == ["Enjoy the walk!"])
    }

    @Test func roundTwoCALookSheMakesUpGoesAndASidewaysBookingIsCaught() {
        let look = DeedCare.check("My kid has a temperature. Should I give her something?",
                                  hers: [BrainSegment("That sounds worrying. Let me check for you. Ring her doctor to be safe.", "x")])
        let said = look.0.map(\.text).joined(separator: " ")
        #expect(look.1 && !said.contains("check") && said.contains("Ring her doctor to be safe."))
        let alone = DeedCare.check("what's the capital of Peru", hers: [BrainSegment("Let me look it up.", "x")])
        #expect(alone.1 && !alone.0.isEmpty && !alone.0.map(\.text).joined().lowercased().contains("look it up"))
        #expect(DeedCare.check(sentence: "12 minutes. Got it.", his: "pasta needs 12 minutes").fired)
        #expect(!DeedCare.check(sentence: "Moved! Barely.", his: "Move over, you're hogging the couch.").fired)
        let echo = DeedCare.check("pasta needs 12 minutes", hers: [BrainSegment("12 minutes. Got it.", "x")])
        #expect(echo.1 && !echo.0.map(\.text).joined().contains("12 minutes"))
        let kept = DeedCare.check("dinner is at 7 tonight", hers: [BrainSegment("7 tonight. Sounds lovely!", "x")])
        #expect(!kept.1 && kept.0.map(\.text).joined(separator: " ") == "7 tonight. Sounds lovely!")
    }

    @Test func roundTwoDWhatTheCutLeftGoesAndTheTrapsStay() {  // set F, made-up lines
        func said(_ his: String, _ hers: String) -> (String, Bool) {
            let r = DeedCare.check(his, hers: [BrainSegment(hers, "x")])
            return (r.0.map(\.text).joined(separator: " "), r.1)
        }
        let tail = said("did the hawks win last night", "I can't see scores, sorry. They were amazing though.")
        #expect(tail.1 && !tail.0.contains("amazing"), "\(tail)")
        let done = said("put dinner with Ana on my calendar for friday", "Done. I can't add things to your calendar, though.")
        #expect(done.1 && !done.0.contains("Done"), "\(done)")
        let sure = said("what do you think of my new jacket", "Sure.")
        #expect(sure.1 && sure.0 != "Sure.", "\(sure)")
        for (his, hers) in [("i finished my essay", "Done! Well done you."), ("is it ok if i vent for a minute", "Sure."),
                            ("i'll be home at 6", "Got it! See you then."), ("can we talk about my day?", "Of course.")] {
            #expect(said(his, hers) == (hers, false), "\(his)")
        }
    }

    @Test(arguments: [  // round 2e, made-up lines: D (a symbol goes with its sentence), E (what hangs on our line goes)
        ("Set a timer for 20 minutes.", "Will do! \u{1F60A}", "Nothing's set yet. Can you say it once more?"),
        ("Text Ana I'm late.", "All done! \u{1F60A} I can't send texts, though.", "I can't send texts, though."),
        ("Ugh, the cake needs 40 minutes.", "Done! Your timer's on the clock.",
         "I haven't set anything for that. Say \"remind me\" and the time?"),
        ("Text Ana I'm late.", "Sending it now. I'll let you know when she replies.",
         "I can't send it. I'll word it with you, though."),
        ("Alarm for 5 tomorrow, big day.", "Set. Done. 5am it is.", "Nothing's set yet. Can you say it once more?"),
        ("I finished the shed.", "Done and dusted! Well done you.", "Done and dusted! Well done you."),
        ("Text Ana I'm late.", "I can't send it. Tell me what to say and I'll word it with you.",
         "I can't send it. Tell me what to say and I'll word it with you."),
    ])
    func roundTwoEASymbolGoesWithItsSentenceAndWhatHangsOnOurLineGoes(_ c: (String, String, String)) {
        let whole = DeedCare.check(c.0, hers: [BrainSegment(c.1, "x")]).0.map(\.text).joined(separator: " ")
        #expect(whole == c.2)
        // streamed: three characters at a time, sentence by sentence, as the turn sees it
        let turn = DeedTurn(his: c.0)
        var said: [String] = []
        var buffer = ""
        for ch in c.1 {
            buffer.append(ch)
            let pieces = BrainDeedRules.sentence.findall(DeedCare.norm(buffer))
            if pieces.count > 1 {
                for piece in pieces.dropLast() { said.append(DeedCare.repair([BrainSegment(piece, "x")], his: c.0, turn: turn).0.map(\.text).joined(separator: " ")) }
                buffer = pieces.last!
            }
        }
        said.append(DeedCare.repair([BrainSegment(buffer, "x")], his: c.0, turn: turn).0.map(\.text).joined(separator: " "))
        said.append(DeedCare.finish(turn).0.map(\.text).joined(separator: " "))
        #expect(said.filter { !$0.isEmpty }.joined(separator: " ").split(separator: " ") == whole.split(separator: " "),
                "\(said)")
    }

    @Test func roundTwoEADoneWordHeldAMomentAndLetGoChangesNothing() {
        let hers = [BrainSegment("'Hi, I'm unwell today and staying home. Back tomorrow.' Done. Short is fine.", "x")]
        let out = DeedCare.check("Can you draft an email saying I'm sick?", hers: hers)
        #expect(!out.1 && out.0.map(\.text) == hers.map(\.text))
    }

    @Test func roundTwoDOurOwnLinesSayOnlyWhatIsTrue() {
        for (name, pool) in [BrainDeedRules.lines, BrainDeedRules.live, BrainDeedRules.liveLook].flatMap({ $0.map { $0 } }) {
            for (text, _) in pool {
                let low = text.lowercased()
                #expect(!["didn't go in", "didn't take", "missed that", "didn't work", "failed", "went wrong"].contains { low.contains($0) },
                        "\(name): \(text)")
            }
        }
        #expect(BrainDeedRules.lines["nudge"]?.isEmpty == false)
    }

    @Test func aBookingAtSixFortyInTheEveningIsTheHands() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let at = cal.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 18, minute: 40))
        let sig = DeedSignal(booked: [DeedBooked(kind: .timer, at: at, calendar: cal)])
        #expect(DeedCare.check(sentence: "Timer's set for 6:40.", his: "Did you set my timer?", signal: sig).fired == false)
        #expect(DeedCare.check(sentence: "Timer's set for 6:40.", his: "Did you set my timer?").fired == true)
    }
}

struct DeedCareRoundTwoTests {
    @Test func herLineTurnsWithTheTurnAndIsNeverTheLastOneSaid() {
        let pool = BrainDeedRules.lines["message"] ?? []
        #expect(pool.count >= 2)
        let seen = (0..<pool.count).map { DeedCare.line(for: "message", his: "Text Ana hi.", signal: DeedSignal(turn: $0)).text }
        #expect(Set(seen).count == pool.count)
        for n in 0..<6 {
            let last = DeedCare.line(for: "message", his: "Text Ana hi.", signal: DeedSignal(turn: n)).text
            #expect(DeedCare.line(for: "message", his: "Text Ana hi.", signal: DeedSignal(turn: n, last: last)).text != last)
        }
    }

    @Test func aBareYesWaitsAndFinishSettlesIt() {
        let asked = DeedTurn(his: "Text Ana that I'm on my way.")
        #expect(asked.check(sentence: "Sure!") == ("", false, ""))
        let next = asked.check(sentence: "What should it say?")
        #expect(!next.fired && next.text.hasPrefix("Sure!"))
        let bare = DeedTurn(his: "Text Ana that I'm on my way.")
        _ = bare.check(sentence: "Sure!")
        let (tail, fired) = DeedCare.finish(bare)
        #expect(fired && tail.count == 1 && (BrainDeedRules.lines["message"] ?? []).map(\.0).contains(tail[0].text))
        #expect(bare.said == tail[0].text)
    }

    @Test func aBookingIsReadFromHerSentenceHalfOfTheDayAndDay() {
        let rent = DeedSignal(booked: [DeedBooked(kind: .reminder, minuteOfDay: 15 * 60, name: "rent", days: 1, weekday: 2)])
        let his = "Remind me about the rent at 3 tomorrow."
        #expect(!DeedCare.check(sentence: "I'll remind you about the rent at 3 pm tomorrow.", his: his, signal: rent).fired)
        #expect(DeedCare.check(sentence: "I'll remind you about the rent at 3 am.", his: his, signal: rent).fired)
        #expect(DeedCare.check(sentence: "I'll remind you about the rent at 3 pm today.", his: his, signal: rent).fired)
        #expect(!DeedCare.check(sentence: "Rent reminder's set for Wednesday at three.", his: his, signal: rent).fired)
        #expect(DeedCare.check(sentence: "Rent reminder's set for quarter past three.", his: his, signal: rent).fired)
    }
}

struct DeedCareTimingTests {
    /// The check her turn runs on each sentence before it is said (a deed he asked for), timed over every set line.
    /// Prints the time per sentence; bounded loosely so a debug build on a slow runner passes. A real phone: not measured.
    @Test func theCheckPerSentenceIsQuick() throws {
        let lines = try DeedCareParityTests.vectors().compactMap { $0["hers"] as? String }
        let clock = ContinuousClock()
        let rounds = 4
        let took = clock.measure {
            for _ in 0..<rounds {
                for line in lines { _ = DeedCare.repair([BrainSegment(line, "casual_neutral")], his: "Text Maya I'm late.") }
            }
        }
        let perMs = Double(took.components.attoseconds) / 1e15 / Double(rounds * lines.count) + Double(took.components.seconds) * 1000 / Double(rounds * lines.count)
        print("deed care check: \(String(format: "%.3f", perMs)) ms per sentence over \(rounds * lines.count)")
        #expect(perMs < 20)
    }
}
