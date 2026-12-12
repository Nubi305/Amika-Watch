import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core's round on fe54d8b (MS-1, MS-2, MS-3, MS-5), over 30 made-up stores of its shape: each fact is
/// said again two or three times in other words (a number, a time, a date, an inflected word), every line filed as
/// the app files it, so each later saying is a fact of its own. Every name, number, date and thing here is invented.
@Suite("Forget and Fix: the same value said again, 30 stores")
struct SameValueBarsTests {
    typealias T = MemoryStoreForgetTests
    static let noon = T.noon

    struct Case {
        let said: String
        let again: [String]
        /// the value the fact states, as a word of it: no fact may hold it for the same subject after Forget or Fix
        let value: String
        /// a line that only names the same person or thing, and another fact about it said in its own turn: both stay
        let names: String
        let other: String
        /// Fix: the first saying, fixed, and the new value
        let fixed: String
        let new: String
    }

    static let cases: [Case] = {
        let people = ["Ottoline", "Bramwell", "Quillon", "Teodric", "Marisol", "Ferrand", "Wendeline", "Aldous",
                      "Corisande", "Leopold", "Ysolde", "Thibault", "Rosamund", "Casimir", "Philippa", "Evander",
                      "Gwendolen", "Lucasta", "Barnaby", "Ottavia", "Severin", "Clemency", "Ignatius", "Perpetua",
                      "Florian", "Hesketh", "Albertine", "Montague", "Isadora", "Radford"]
        let months = ["March", "April", "June", "July", "August", "September", "October", "November"]
        let foods = ["cashews", "walnuts", "pistachios", "lentils", "mussels"]
        let things = ["oboe", "bassoon", "harp", "cello", "trombone"]
        return people.indices.map { i -> Case in
            let n = people[i]
            let code = String(3100 + i * 211), code2 = String(5200 + i * 37)
            let (h, m) = (5 + i % 5, 10 + (i * 7) % 49)
            let time = "\(h):\(m)", time2 = "\(h + 1):\(m)"
            let month = months[i % months.count], day = 11 + i % 17, day2 = 3 + i % 7
            switch i % 6 {
            case 0:
                return Case(said: "My locker code at the gym is \(code).",
                            again: ["I open my gym locker with \(code).", "The combination for the locker is \(code)."],
                            value: code, names: "The gym was busy this morning.", other: "My gym has a new climbing wall.",
                            fixed: "My locker code at the gym is \(code2).", new: code2)
            case 1:
                return Case(said: "\(n)'s flight lands at \(time) tonight, I think.",
                            again: ["\(n)'s plane is landing at \(time).", "Remember \(n) gets in at \(time)."],
                            value: String(m), names: "\(n) sends her love.", other: "My cousin \(n) moved to Lindenfold in the spring.",
                            fixed: "\(n)'s flight lands at \(time2) tonight, I think.", new: String(h + 1))
            case 2:
                return Case(said: "My dentist appointment is on \(month) \(day).",
                            again: ["The dentist is the \(day)th of \(month).", "Remember I see the dentist on \(month) \(day)."],
                            value: String(day), names: "My dentist retired last year, apparently.", other: "My dentist plays the bagpipes.",
                            fixed: "My dentist appointment is on \(month) \(day2).", new: String(day2))
            case 3:
                let f = foods[i % foods.count]
                return Case(said: "I'm allergic to \(f).",
                            again: ["\(f.prefix(1).uppercased() + f.dropFirst()) make me really ill, I'm allergic.",
                                    "Remember I have an allergy to \(f)."],
                            value: f, names: "\(n) brought cake to work.", other: "\(n) is my neighbour.",
                            fixed: "I'm allergic to apricots.", new: "apricots")
            case 4:
                let t = things[i % things.count]
                return Case(said: "My cousin \(n) is learning the \(t).",
                            again: ["\(n) has been learning to play the \(t).", "\(n) learns the \(t) on Saturdays now."],
                            value: t, names: "I bumped into \(n) at the bakery.", other: "My cousin \(n) has a new puppy.",
                            fixed: "My cousin \(n) is learning the ukulele.", new: "ukulele")
            default:
                return Case(said: "My landlord raised the rent to \(code) a month.",
                            again: ["Remember the rent is \(code) now.", "I pay \(code) rent for the flat each month."],
                            value: code, names: "My landlord fixed the boiler.", other: "My landlord lives in Ashcombe.",
                            fixed: "My landlord raised the rent to \(code2) a month.", new: code2)
            }
        }
    }()

    static func make(_ c: Case, _ i: Int) throws -> (MemoryStore, T.Clock) {
        let clock = T.Clock(noon - 9000)
        let store = try T.store(clock)
        try T.filler(store, count: 3, from: noon - 9000)
        try T.say(store, "s\(i)", c.said, at: noon - 6000)
        try T.say(store, "o\(i)", c.other, at: noon - 5500)
        for (j, line) in c.again.enumerated() {
            try T.say(store, "a\(i)-\(j)", line, at: noon - 5000 + Double(j) * 500, reply: "Noted.")
        }
        try T.say(store, "n\(i)", c.names, at: noon - 2000, reply: "How nice.")
        clock.set(noon)
        return (store, clock)
    }

    static func word(_ w: String, in text: String) -> Bool {
        text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains { $0 == Substring(w.lowercased()) }
    }

    static func first(_ store: MemoryStore, _ c: Case, _ i: Int) throws -> MemoryEntry? {
        try store.entries().first { (try? store.sourceTurns(ofKey: $0.key))?.contains("s\(i)") == true && word(c.value, in: $0.text) }
    }

    @Test("MS-1, MS-3: Forget leaves no fact stating the value; name-only lines and other facts about them stay; the sheet showed it")
    func forgetSameValue() throws {
        var held = 0, otherGone = 0, namesGone = 0, unshown = 0, stayingSilent = 0, bytes = 0, refiled = 0
        var notes: [String] = []
        for (i, c) in Self.cases.enumerated() {
            let (store, _) = try Self.make(c, i)
            guard let fact = try Self.first(store, c, i) else {
                let heldTexts = try store.entries().map { "\($0.text) <- \((try? store.sourceTurns(ofKey: $0.key)) ?? [])" }
                Issue.record("\(i): no first fact: \(heldTexts)"); continue
            }
            refiled += try store.facts().filter { $0.key != fact.key && Self.word(c.value, in: $0.text) }.count
            let before = try store.facts()
            let turnsBefore = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text })
            let plan = try #require(try store.forgetPlan(key: fact.key))
            // round 4d: a row that states the value without the whole fact is offered unticked; the person ticks it
            let ticked = Set(plan.maybe.filter { Self.word(c.value, in: $0.text ?? "") }.map(\.id))
            guard case .forgotten = try store.forget(key: fact.key, shown: plan, also: ticked) else { Issue.record("\(i): changed"); continue }
            let after = try store.facts()
            let left = after.filter { Self.word(c.value, in: $0.text) && !Self.word(c.value, in: c.other) }
            if !left.isEmpty { held += 1; notes.append("\(i) held: \(left.map(\.text))") }
            if !after.contains(where: { $0.text.contains(c.other.dropLast()) || (try? store.sourceTurns(ofKey: $0.key))?.contains("o\(i)") == true }) {
                otherGone += 1; notes.append("\(i) other went")
            }
            let turnsAfter = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text })
            if !turnsAfter.contains("n\(i)") { namesGone += 1; notes.append("\(i) names went") }
            for j in c.again.indices where turnsAfter.contains("a\(i)-\(j)") { notes.append("\(i) again \(j) stayed") }
            unshown += turnsBefore.subtracting(turnsAfter).subtracting(plan.lines.map(\.id))
                .subtracting(ticked.filter { $0.hasPrefix("turn:") }.map { String($0.dropFirst(5)) }).count
            let goneFacts = before.filter { b in !after.contains { $0.key == b.key } && b.key != fact.key }
            unshown += goneFacts.filter { !plan.facts.contains($0.text) && !ticked.contains("fact:" + $0.key) }.count
            // what stays that shares a distinctive word or the value is on the sheet: never "nothing stays" wrongly
            let stays = after.filter { a in plan.needles.names(a.text) != nil }
            if !stays.isEmpty && plan.staying.isEmpty { stayingSilent += 1 }
            bytes += try T.onDisk(store, c.value).count > 0 && !c.other.contains(c.value) && !c.names.contains(c.value)
                && c.value.count >= 4 ? 1 : 0
        }
        #expect(refiled >= 30, "the stores file each saying again: \(refiled)")
        #expect(held == 0, "\(notes)")
        #expect(otherGone == 0, "\(notes)")
        #expect(namesGone == 0, "\(notes)")
        #expect(unshown == 0)
        #expect(stayingSilent == 0)
        #expect(bytes == 0)
    }

    @Test("MS-2: Fix changes every entry stating the old value; recall gives the new one, never the old")
    func fixSameValue() throws {
        var oldRecalled = 0, newRecalled = 0, oldListed = 0, unshown = 0
        var notes: [String] = []
        for (i, c) in Self.cases.enumerated() {
            let (store, _) = try Self.make(c, i)
            guard let fact = try Self.first(store, c, i) else { Issue.record("\(i): no first fact"); continue }
            let before = try store.facts()
            let plan = try #require(try store.fixPlan(key: fact.key, text: c.fixed))
            // round 4d: a row that states the old value in other words is offered unticked; the person ticks it
            // (the lines that say it again, and what was filed from them: "the 13th of June" too)
            let again = Set(c.again.indices.map { "a\(i)-\($0)" })
            let ticked = Set(plan.maybe.filter { m in
                Self.word(c.value, in: m.text ?? "") || again.contains(String(m.id.dropFirst(5)))
                    || (m.id.hasPrefix("fact:") && ((try? store.sourceTurns(ofKey: String(m.id.dropFirst(5)))).map { !$0.isEmpty && Set($0).isSubset(of: again) } ?? false))
            }.map(\.id))
            #expect(try store.fix(key: fact.key, text: c.fixed, shown: plan, also: ticked) == .fixed)
            let after = try store.facts()
            let stating = after.filter { Self.word(c.value, in: $0.text) && !Self.word(c.value, in: c.other)
                && !Self.word(c.value, in: c.fixed) }
            if !stating.isEmpty { oldListed += 1; notes.append("\(i) listed: \(stating.map(\.text))") }
            let gone = before.filter { b in b.key != fact.key && !after.contains { $0.key == b.key } }
            unshown += gone.filter { !plan.facts.contains($0.text) && !ticked.contains("fact:" + $0.key) }.count
            var recalled: [String] = []
            for q in [c.said, c.fixed] + c.again { recalled.append(try store.recall(q, skipRecent: 0).block()) }
            if !Self.word(c.value, in: c.fixed), recalled.contains(where: { Self.word(c.value, in: $0) }) {
                oldRecalled += 1; notes.append("\(i) old recalled")
            }
            if recalled.contains(where: { Self.word(c.new, in: $0) }) { newRecalled += 1 } else { notes.append("\(i) new not recalled") }
            // the other fact about the same person or thing is still held
            if !after.contains(where: { (try? store.sourceTurns(ofKey: $0.key))?.contains("o\(i)") == true }) { notes.append("\(i) other went") }
        }
        #expect(oldListed == 0, "\(notes)")
        #expect(oldRecalled == 0, "\(notes)")
        #expect(newRecalled == 30, "\(notes)")
        #expect(unshown == 0)
        #expect(!notes.contains { $0.hasSuffix("other went") }, "\(notes)")
    }

    @Test("MS-5: a retired sentence in her history under a key the list does not show goes with the Forget")
    func historyUnderAnotherKey() throws {
        let clock = T.Clock(Self.noon - 900)
        let store = try T.store(clock)
        try T.say(store, "s", "My locker code at the gym is 4417.", at: Self.noon - 900)
        let key = try #require(try store.facts().first?.key)
        try store.write("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('life:retired', 'life', ?, ?, ?)",
                        [.text("I open my gym locker with 4417."), .real(Self.noon - 800), .real(Self.noon - 700)])
        clock.set(Self.noon)
        let plan = try #require(try store.forgetPlan(key: key))
        // round 4d: "I open my gym locker with 4417" lacks the fact's "code": offered unticked; the person ticks it
        let ticked = Set(plan.maybe.filter { ($0.text ?? "").contains("4417") }.map(\.id))
        #expect(!ticked.isEmpty, "the retired sentence was not offered")
        guard case .forgotten = try store.forget(key: key, shown: plan, also: ticked) else { Issue.record("changed"); return }
        #expect(try store.history().allSatisfy { !$0.text.contains("4417") })
        #expect(try T.onDisk(store, "4417").isEmpty)
    }

    @Test("MS-6: Delete All ends the Undo window: a restore after it puts nothing back")
    func deleteAllEndsUndo() throws {
        let clock = T.Clock(Self.noon)
        let store = try T.store(clock)
        try T.say(store, "s", "My locker code at the gym is 4417.", at: Self.noon - 60)
        let key = try #require(try store.facts().first?.key)
        let gone = try #require(try store.forget(key: key))
        try store.deleteAll()
        try store.restore(gone)
        #expect(try store.facts().isEmpty)
        #expect(try T.onDisk(store, "4417").isEmpty)
    }
}
