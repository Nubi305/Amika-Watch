import Foundation
import Testing
@testable import AmikaCore

/// Round 3 of memory-see (the lead's plan, approved 2026-12-07): 30 made-up Forget stores and 20 Fix stores, built
/// around the forms fable-review-core named (a number as a word and as digits, a time in two notations, a number with
/// and without its comma, a unit and its short form, an everyday name for a thing, a pet's or boat's name used alone
/// later, a diet and its plain description) plus a medicine dose and a slashed date. None is the reviewer's set.
/// Every name, number, date and thing here is invented.
@Suite("Forget and Fix: the value in other forms, the two headings, 30 + 20 stores")
struct FormsBarsTests {
    typealias T = MemoryStoreForgetTests
    static let noon = T.noon

    struct Case {
        let cls: String
        let said: String
        /// the same value said again in other forms: each line states it
        let again: [String]
        /// another fact about the same person or thing, a line that only names them, a line that shares a word: none states it
        let other: String
        let names: String
        let decoy: String
        /// the value as it may be written on disk (each at least four characters): none may be left after every listed row is ticked
        let bytes: [String]
        /// Fix: the first saying fixed, the new value as a word of it
        var fixed: String? = nil
        var new: String? = nil
    }

    static let people = ["Ottwin", "Brannagh", "Quenby", "Tamsine", "Marivel", "Fennimore", "Wendaline", "Alder", "Corvina",
                         "Leofric", "Ysmay", "Thorold", "Rosalind", "Casimira", "Philbert", "Evadne", "Gwenllian", "Lucan",
                         "Barnabas", "Ottilie", "Sevrin", "Clemence", "Ignace", "Perrin", "Floris", "Heskel", "Albreda",
                         "Montrose", "Isaura", "Radulf"]
    static let pets = ["Biscuit", "Crumpet", "Waffles", "Pickle", "Noodle", "Toffee"]
    static let boats = ["Marigold", "Kestrel", "Halcyon", "Starling", "Peregrine", "Wagtail"]
    static let towns = ["Holloway", "Ashgrove", "Pennick", "Larchmont", "Oxbury", "Fallowby"]
    static let words = ["thirty", "forty", "fifty", "sixty"]

    static let cases: [Case] = (0..<30).map { i in
        let n = people[i], town = towns[i % towns.count]
        switch i % 10 {
        case 0:
            let tens = 30 + 10 * (i % 4), units = 2 + i % 7, age = tens + units
            let said = "\(words[(tens - 30) / 10].capitalized)-\(["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"][units])"
            return Case(cls: "number word", said: "My uncle \(n) turns \(said.lowercased()) on Saturday.",
                        again: ["\(n) will be \(age) this weekend.", "Remember \(n)'s \(age)th birthday party is Saturday."],
                        other: "My uncle \(n) keeps bees in \(town).", names: "\(n) phoned this afternoon.",
                        decoy: "I read about a birthday party in the paper.", bytes: [said.lowercased(), "\(age)th"],
                        fixed: "My uncle \(n) turns \(age + 1) on Saturday.", new: "\(age + 1)")
        case 1:
            let h = 6 + i % 4, m = 15 + (i * 7) % 40
            return Case(cls: "time", said: "My train to \(town) leaves at \(h):\(m)pm, I think.",
                        again: ["The \(town) train goes at \(h + 12):\(m).", "Remember the train is at \(h):\(m) in the evening."],
                        other: "The \(town) line has new carriages.", names: "\(town) was lovely last spring.",
                        decoy: "My friend's train was cancelled on Friday.", bytes: ["\(h):\(m)", "\(h + 12):\(m)"],
                        fixed: "My train to \(town) leaves at \(h + 1):\(m)pm, I think.", new: "\(h + 1):\(m)")
        case 2:
            let k = 41 + i, full = "\(k),\(["000", "500", "250"][i % 3])"
            let plain = full.replacingOccurrences(of: ",", with: "")
            return Case(cls: "comma", said: "My new salary at \(town) Mills is \(full) a year.",
                        again: ["I'll be earning \(plain) now, before tax.", "Remember my pay went up to \(plain) a year."],
                        other: "\(town) Mills has a new canteen.", names: "My manager at \(town) Mills is retiring.",
                        decoy: "The tax office wrote about last year.", bytes: [full, plain],
                        fixed: "My new salary at \(town) Mills is \(k + 3),000 a year.", new: "\(k + 3)000")
        case 3:
            let kg = 61 + i
            return Case(cls: "unit", said: "I weigh \(kg) kilos now, the doctor says.",
                        again: ["Down to \(kg)kg on the scales this morning.", "My weight is \(kg) kg, finally."],
                        other: "The doctor wants me walking more.", names: "My scales need a new battery.",
                        decoy: "The doctor's waiting room was packed.", bytes: ["\(kg) kilos", "\(kg)kg", "\(kg) kg"],
                        fixed: "I weigh \(kg - 2) kilos now, the doctor says.", new: "\(kg - 2)")
        case 4:
            let inch = 40 + i
            return Case(cls: "colloquial", said: "We bought a new \(inch) inch telly from \(town) Electricals.",
                        again: ["The \(inch) inch television arrived today.", "Our new TV is \(inch) inches, it's huge."],
                        other: "\(town) Electricals is closing down.", names: "My neighbour bought a radio.",
                        decoy: "I watched a film last night.", bytes: ["\(inch) inch"],
                        fixed: "We bought a new \(inch + 5) inch telly from \(town) Electricals.", new: "\(inch + 5)")
        case 5:
            let pet = pets[i % pets.count]
            return Case(cls: "pet name", said: "My dog is called \(pet).",
                        again: ["\(pet) chewed my slipper again.", "Took \(pet) to the park after lunch."],
                        other: "My dog hates the vacuum cleaner.", names: "The park was busy after lunch.",
                        decoy: "My slipper has a hole in it.", bytes: [pet])
        case 6:
            return Case(cls: "diet", said: "My sister \(n) is vegan now.",
                        again: ["\(n) eats no animal products these days.", "Remember \(n) is plant-based when she visits."],
                        other: "My sister \(n) lives in \(town).", names: "\(n) visits on Sunday.",
                        decoy: "The farm shop sells animal feed.", bytes: ["vegan", "no animal products", "plant-based"])
        case 7:
            let boat = boats[i % boats.count]
            return Case(cls: "boat name", said: "Our boat is called the \(boat).",
                        again: ["We took the \(boat) out on the lake.", "The \(boat) needs new sails this year."],
                        other: "Our boat club meets on Thursdays.", names: "The lake was calm today.",
                        decoy: "We need new curtains this year.", bytes: [boat])
        case 8:
            let mg = 20 + 5 * (i % 6)
            let spoken = ["twenty", "twenty-five", "thirty", "thirty-five", "forty", "forty-five"][i % 6]
            return Case(cls: "medicine", said: "I take \(mg)mg of quellopram every morning.",
                        again: ["My quellopram dose is \(spoken) milligrams.", "Remember I'm on \(mg) mg of quellopram."],
                        other: "My pharmacist in \(town) is very kind.", names: "I forgot my pills at work.",
                        decoy: "Every morning I walk to the shop.", bytes: ["\(mg)mg", "\(mg) mg", spoken + " milligrams"],
                        fixed: "I take \(mg + 10)mg of quellopram every morning.", new: "\(mg + 10)")
        default:
            let (mo, d) = (3 + i % 7, 4 + i % 9)
            let name = ["", "", "", "March", "April", "May", "June", "July", "August", "September"][mo]
            return Case(cls: "date", said: "\(n)'s birthday is on \(name) \(d).",
                        again: ["\(n)'s birthday is the \(d)th of \(name).", "Remember \(n) was born \(mo)/\(d)/1990."],
                        other: "\(n) is my oldest friend.", names: "I bumped into \(n) at the market.",
                        decoy: "My birthday cake recipe needs more butter.", bytes: ["\(name) \(d)", "\(d)th of \(name)", "\(mo)/\(d)/1990"],
                        fixed: "\(n)'s birthday is on \(name) \(d - 1).", new: "\(d - 1)")
        }
    }

    static func make(_ c: Case, _ i: Int) throws -> (MemoryStore, T.Clock) {
        let clock = T.Clock(noon - 9000)
        let store = try T.store(clock)
        try T.filler(store, count: 3, from: noon - 9000)
        try T.say(store, "s\(i)", c.said, at: noon - 6000)
        try T.say(store, "o\(i)", c.other, at: noon - 5500)
        for (j, line) in c.again.enumerated() { try T.say(store, "a\(i)-\(j)", line, at: noon - 5000 + Double(j) * 500, reply: "Noted.") }
        try T.say(store, "n\(i)", c.names, at: noon - 2500, reply: "How nice.")
        try T.say(store, "d\(i)", c.decoy, at: noon - 2000, reply: "Oh?")
        clock.set(noon)
        return (store, clock)
    }

    static func stating(_ c: Case, _ i: Int) -> Set<String> { Set(["s\(i)"] + c.again.indices.map { "a\(i)-\($0)" }) }

    /// The rows that state the value: its turns, and every fact or history row that came from them or writes it.
    static func statingRows(_ store: MemoryStore, _ c: Case, _ i: Int) throws -> Set<String> {
        let turns = stating(c, i)
        var out = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text }.filter(turns.contains).map { "turn:" + $0 })
        for f in try store.facts() {
            let src = Set(try store.sourceTurns(ofKey: f.key))
            if (!src.isEmpty && src.isSubset(of: turns)) || c.bytes.contains(where: { f.text.lowercased().contains($0.lowercased()) }) {
                out.insert("fact:" + f.key)
            }
        }
        return out
    }

    static func rowIds(_ store: MemoryStore) throws -> Set<String> {
        var out = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text }.map { "turn:" + $0 })
        out.formUnion(try store.facts().map { "fact:" + $0.key })
        return out
    }

    static func listed(_ plan: ForgetPlan, _ store: MemoryStore, _ key: String) throws -> (first: Set<String>, second: Set<String>) {
        var first = Set(plan.lines.map { "turn:" + $0.id })
        let texts = Set(plan.facts)
        first.formUnion(try store.facts().filter { texts.contains($0.text) || $0.key == key }.map { "fact:" + $0.key })
        return (first, Set(plan.maybe.map(\.id)))
    }

    static func median(_ xs: [Int]) -> Int { xs.isEmpty ? 0 : xs.sorted()[xs.count / 2] }

    @Test("Forget: every row stating the value is listed; all ticked leaves none, as rows or bytes; defaults cost little")
    func forgetBars() throws {
        var unlisted = 0, unlistedReworded = 0, statedAllTicked = 0, bytes = 0, cost = 0, untickedTouched = 0, undoExact = 0
        var firstUnrelated: [Int] = [], secondUnrelated: [Int] = [], secondAll: [Int] = []
        var notes: [String] = []
        for (i, c) in Self.cases.enumerated() {
            // defaults: only the first heading
            let (store, _) = try Self.make(c, i)
            guard let fact = try store.entries().first(where: { (try? store.sourceTurns(ofKey: $0.key))?.contains("s\(i)") == true }) else {
                Issue.record("\(i) \(c.cls): no first fact: \(try store.entries().map(\.text))"); continue
            }
            let says = try Self.statingRows(store, c, i)
            let before = try Self.rowIds(store)
            let snapshot = try T.allRows(store).sorted()
            let plan = try #require(try store.forgetPlan(key: fact.key))
            let (first, second) = try Self.listed(plan, store, fact.key)
            let left = says.subtracting(first).subtracting(second)
            if !left.isEmpty { unlisted += 1; notes.append("\(i) \(c.cls) unlisted \(left)") }
            firstUnrelated.append(first.subtracting(says).count)
            secondUnrelated.append(second.subtracting(says).count)
            secondAll.append(second.count)
            if !first.subtracting(says).isEmpty { notes.append("\(i) \(c.cls) first unrelated \(first.subtracting(says))") }
            guard case .forgotten(let gone) = try store.forget(key: fact.key, shown: plan) else { Issue.record("\(i) changed"); continue }
            let removed = before.subtracting(try Self.rowIds(store))
            if !removed.subtracting(first).isEmpty { untickedTouched += 1; notes.append("\(i) removed unshown \(removed.subtracting(first))") }
            if !removed.subtracting(says).isEmpty { cost += 1; notes.append("\(i) \(c.cls) cost \(removed.subtracting(says))") }
            try store.restore(gone)
            let back = try T.allRows(store).sorted()
            if back == snapshot { undoExact += 1 } else {
                notes.append("\(i) undo not exact: \(Set(snapshot).symmetricDifference(back))")
            }

            // every listed row ticked
            let (store2, _) = try Self.make(c, i)
            let fact2 = try #require(try store2.entries().first(where: { (try? store2.sourceTurns(ofKey: $0.key))?.contains("s\(i)") == true }))
            let plan2 = try #require(try store2.forgetPlan(key: fact2.key))
            guard case .forgotten = try store2.forget(key: fact2.key, shown: plan2, also: Set(plan2.maybe.map(\.id))) else {
                Issue.record("\(i) changed (ticked)"); continue
            }
            let stillSays = try Self.statingRows(store2, c, i)
            if !stillSays.isEmpty { statedAllTicked += 1; notes.append("\(i) \(c.cls) still says \(stillSays)") }
            for b in c.bytes where try !T.onDisk(store2, b).isEmpty { bytes += 1; notes.append("\(i) \(c.cls) bytes \(b)") }
        }
        print("forms-bars forget: unlisted \(unlisted)/30 (reworded \(unlistedReworded)), all ticked still stating \(statedAllTicked)/30, "
              + "bytes \(bytes), cost \(cost)/30, unticked touched \(untickedTouched), undo exact \(undoExact)/30, "
              + "first-heading unrelated median \(Self.median(firstUnrelated)) max \(firstUnrelated.max() ?? 0), "
              + "second-heading unrelated median \(Self.median(secondUnrelated)) max \(secondUnrelated.max() ?? 0), "
              + "second-heading rows median \(Self.median(secondAll)) max \(secondAll.max() ?? 0)")
        print("forms-bars notes: \(notes)")
        #expect(unlisted == 0, "\(notes)")
        #expect(statedAllTicked == 0, "\(notes)")
        #expect(bytes == 0, "\(notes)")
        #expect(cost <= 1, "\(notes)")
        #expect(untickedTouched == 0, "\(notes)")
        #expect(undoExact == 30, "\(notes)")
        #expect(Self.median(secondUnrelated) <= 2, "\(secondUnrelated)")
    }

    @Test("Fix: with every listed row ticked no other entry states the old value; recall gives the new one, never the old")
    func fixBars() throws {
        let fixes = Self.cases.enumerated().filter { $0.element.fixed != nil }.prefix(20)
        var stillOld = 0, oldRecalled = 0, newRecalled = 0, unlisted = 0
        var notes: [String] = []
        for (i, c) in fixes {
            let (store, _) = try Self.make(c, i)
            guard let fact = try store.entries().first(where: { (try? store.sourceTurns(ofKey: $0.key))?.contains("s\(i)") == true }) else {
                Issue.record("\(i): no first fact"); continue
            }
            let says = try Self.statingRows(store, c, i).subtracting(["fact:" + fact.key])
            let plan = try #require(try store.fixPlan(key: fact.key, text: c.fixed!))
            var shown = Set(plan.lines.map { "turn:" + $0.id }).union(plan.maybe.map(\.id))
            shown.formUnion(try store.facts().filter { plan.facts.contains($0.text) }.map { "fact:" + $0.key })
            let left = says.subtracting(shown)
            if !left.isEmpty { unlisted += 1; notes.append("\(i) \(c.cls) unlisted \(left)") }
            #expect(try store.fix(key: fact.key, text: c.fixed!, shown: plan, also: Set(plan.maybe.map(\.id))) == .fixed)
            let after = try store.facts().filter { f in c.bytes.contains { f.text.lowercased().contains($0.lowercased()) } }
            if !after.isEmpty { stillOld += 1; notes.append("\(i) \(c.cls) still \(after.map(\.text))") }
            var recalled: [String] = []
            for q in [c.said, c.fixed!] + c.again { recalled.append(try store.recall(q, skipRecent: 0).block()) }
            if recalled.contains(where: { r in c.bytes.contains { r.lowercased().contains($0.lowercased()) } }) {
                oldRecalled += 1; notes.append("\(i) \(c.cls) old recalled")
            }
            if recalled.contains(where: { MemoryForms.normalize($0).contains(c.new!) }) { newRecalled += 1 }
            else { notes.append("\(i) \(c.cls) new not recalled") }
        }
        print("forms-bars fix (\(fixes.count) stores): unlisted \(unlisted), another entry states the old value with all ticked \(stillOld), "
              + "old recalled \(oldRecalled), new recalled \(newRecalled)/\(fixes.count); notes \(notes)")
        #expect(fixes.count == 20)
        #expect(unlisted == 0, "\(notes)")
        #expect(stillOld == 0, "\(notes)")
        #expect(oldRecalled == 0, "\(notes)")
        #expect(newRecalled == fixes.count, "\(notes)")
    }
}

/// What the two headings cannot reach (the stated limit): the same value reworded so that it shares no term, number,
/// unit, synonym or table entry with the fact. Counted, not held to a bar here; the sheet says it out loud.
@Suite("Forget: the stated limit, reworded values")
struct FormsLimitTests {
    typealias T = MemoryStoreForgetTests

    @Test func rewordedIsCounted() throws {
        let cases: [(said: String, reworded: String)] = [
            ("My locker code at the gym is 4417.", "The locker at the gym opens with four four one seven."),
            ("My sister Wren is allergic to cashews.", "Wren can't go near those kidney-shaped nuts."),
            ("I weigh 70 kilos now, the doctor says.", "I'm just over eleven stone these days."),
        ]
        var unlisted = 0, listedSecond = 0
        for (i, c) in cases.enumerated() {
            let clock = T.Clock(T.noon - 900)
            let store = try T.store(clock)
            try T.say(store, "s\(i)", c.said, at: T.noon - 900)
            try T.say(store, "r\(i)", c.reworded, at: T.noon - 600)
            clock.set(T.noon)
            guard let fact = try store.entries().first(where: { (try? store.sourceTurns(ofKey: $0.key))?.contains("s\(i)") == true }) else {
                Issue.record("\(i): no first fact"); continue
            }
            let plan = try #require(try store.forgetPlan(key: fact.key))
            if plan.lines.contains(where: { $0.id == "r\(i)" }) { continue }
            if plan.maybe.contains(where: { $0.id == "turn:r\(i)" }) { listedSecond += 1 } else { unlisted += 1 }
        }
        print("forms-limit reworded: unlisted \(unlisted) of \(cases.count), under the second heading \(listedSecond)")
    }
}

/// How long one Forget takes on Linux (this machine, not a phone: the phone is not measured), at 200, 2,000 and
/// 10,000 rows. Run with AMIKA_FORGET_TIMING=1; the numbers go in the round's report.
@Suite("Forget: time on Linux at 200, 2,000 and 10,000 rows", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_FORGET_TIMING"] == "1"))
struct ForgetTimingTests {
    typealias T = MemoryStoreForgetTests

    @Test(arguments: [200, 2000, 10000])
    func timeOneForget(rows: Int) throws {
        let clock = T.Clock(T.noon - Double(rows) * 10 - 1000)
        let store = try T.store(clock)
        let towns = ["Brindle", "Oxwater", "Fennick", "Tallowby", "Marrow Cove", "Ashgrove", "Pennick"]
        let things = ["pears", "plums", "a kettle", "string", "stamps", "bread", "a lamp"]
        for i in 0..<rows {
            let at = T.noon - Double(rows - i) * 10 - 500
            let text = "I walked to \(towns[i % 7]) at \(1 + i % 12):\(10 + i % 50) and bought \(i % 90 + 2) \(things[(i / 7) % 7]) for \(i % 400 + 100)."
            if i % 10 == 0 { try T.say(store, "f\(i)", text, at: at) } else {
                try store.addTurn(turnId: "f\(i)", userText: text, replyText: "Oh, nice.", replyRaw: "Oh, nice.", at: at)
            }
        }
        try T.say(store, "s", "My locker code at the gym is 4417.", at: T.noon - 300)
        try T.say(store, "a", "I open my gym locker with 4417.", at: T.noon - 200)
        clock.set(T.noon)
        let key = try #require(try store.facts().first { $0.text.contains("4417") }?.key)
        let start = Date()
        let plan = try #require(try store.forgetPlan(key: key))
        let planned = Date()
        guard case .forgotten = try store.forget(key: key, shown: plan) else { Issue.record("changed"); return }
        let done = Date()
        let count = try store.read("SELECT (SELECT COUNT(*) FROM turns) + (SELECT COUNT(*) FROM facts)").first?[0].int ?? 0
        print(String(format: "forget-timing rows %d (turns+facts %d): sheet %.0f ms, tap %.0f ms, second heading %d",
                     rows, count, planned.timeIntervalSince(start) * 1000, done.timeIntervalSince(planned) * 1000, plan.maybe.count))
    }
}
