import Foundation
import Testing
@testable import AmikaCore

/// The freeze bars for the delete path (the lead, memory-see 21:45), over 30 made-up facts: a turn that says the
/// forgotten fact goes (at least 27 of 30); a turn that only names the same thing stays (at most 2 of 30 go); no other
/// fact goes without a shared source; nothing goes that the confirm (forgetPlan) did not show first; and the words are
/// gone from the file and its log. Every name, place and thing here is invented.
@Suite("Forget: the freeze bars, 30 cases")
struct ForgetBarsTests {
    typealias T = MemoryStoreForgetTests
    static let noon = T.noon

    /// (the person's own sentence, a later turn that says the same fact in other words, a turn that only names it,
    /// another fact said in another turn that names the same thing, the words the byte test looks for)
    static let cases: [(said: String, says: String, names: String, other: String, bytes: String)] = {
        let names = ["Ottoline", "Bramwell", "Quillon", "Teodric", "Marisol", "Ferrand", "Wendeline", "Aldous",
                     "Corisande", "Leopold", "Ysolde", "Thibault", "Rosamund", "Casimir", "Philippa", "Evander",
                     "Gwendolen", "Lucasta", "Barnaby", "Ottavia", "Severin", "Clemency", "Ignatius", "Perpetua",
                     "Florian", "Hesketh", "Albertine", "Montague", "Isadora", "Radford"]
        let things = ["oboe", "bassoon", "harp", "cello", "trombone", "violin", "clarinet", "banjo", "accordion", "piccolo",
                      "ukulele", "mandolin", "tuba", "sitar", "harpsichord", "zither", "flute", "bagpipes", "marimba",
                      "theremin", "lute", "dulcimer", "euphonium", "glockenspiel", "cornet", "viola", "recorder",
                      "harmonium", "xylophone", "bodhran"]
        let places = ["Pellow Quay", "Ashcombe", "Tarnwick", "Dunmere", "Holloway Fen", "Brackenridge", "Saltmarsh",
                      "Kestrel Hill", "Wyvern Lane", "Orchard Row"]
        return names.indices.map { i in
            let (n, t) = (names[i], things[i])
            let p = places[i % places.count]
            return ("My cousin \(n) is learning the \(t) at \(p).",
                    i % 2 == 0 ? "Did I tell you that \(n), my cousin, practises the \(t) every evening?" : "My cousin \(n) practises the \(t) every evening now.",
                    i % 3 == 0 ? "\(n) called me last night." : i % 3 == 1 ? "I bumped into \(n) at the bakery." : "\(n) sends her love.",
                    "\(n) moved to Lindenfold in the spring.",
                    "learning the \(t)")
        }
    }()

    // Round 4d (the lead, heading 1 by construction): a line that says the fact in other words, without its whole
    // value, is offered under the second heading and goes when ticked; it is no longer ticked for them. The bar
    // counts it as offered and, ticked, gone.
    @Test("The bars: say ≥ 27/30 offered and, ticked, go; name-only ≤ 2/30 go; 0 facts without a shared source, 0 unshown, 0 bytes")
    func bars() throws {
        var saysGone = 0, namesGone = 0, otherFactsGone = 0, unshown = 0, byteHits = 0, copiesLeft = 0, refiledSeen = 0
        var notes: [String] = []
        for (i, c) in Self.cases.enumerated() {
            let clock = T.Clock(Self.noon - 9000)
            let store = try T.store(clock)
            try T.filler(store, count: 3, from: Self.noon - 9000)
            try T.say(store, "s\(i)", c.said, at: Self.noon - 5000)
            try T.say(store, "o\(i)", c.other, at: Self.noon - 4000)
            // every line goes through learnFrom, as the app files it (fable-review-core's stores do the same): the
            // line that says the fact again may file it again, and Forget takes both
            try T.say(store, "y\(i)", c.says, at: Self.noon - 3000, reply: "That sounds lovely.")
            try T.say(store, "n\(i)", c.names, at: Self.noon - 2000, reply: "How nice.")
            clock.set(Self.noon)
            let thing = c.bytes.split(separator: " ").last.map(String.init) ?? ""
            guard let fact = try store.facts().first(where: { $0.text.lowercased().contains(thing) }) else {
                notes.append("\(i): no fact for \(c.said)"); continue
            }
            let othersBefore = try store.facts().filter { $0.key != fact.key }
            if try othersBefore.contains(where: { try store.sourceTurns(ofKey: $0.key) == ["y\(i)"] && $0.text.contains(thing) }) {
                refiledSeen += 1
            }
            let turnsBefore = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text })
            let plan = try #require(try store.forgetPlan(key: fact.key))
            // the person ticks what says it under the second heading: the line, and a copy filed from it
            let ticked = Set(plan.maybe.filter { m in
                m.id == "turn:y\(i)" || ((try? store.sourceTurns(ofKey: String(m.id.dropFirst(5))))?.allSatisfy { $0 == "y\(i)" } == true
                                          && m.id.hasPrefix("fact:") && (m.text ?? "").contains(thing))
            }.map(\.id))
            guard case .forgotten(let gone) = try store.forget(key: fact.key, shown: plan, also: ticked) else {
                Issue.record("\(i): not forgotten"); continue
            }
            let turnsAfter = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text })
            if !turnsAfter.contains("y\(i)") { saysGone += 1 } else { notes.append("\(i): says stayed") }
            if !turnsAfter.contains("n\(i)") { namesGone += 1; notes.append("\(i): names went") }
            // the confirm showed every line and every other fact that went
            let shownLines = Set(plan.lines.map(\.id)).union(ticked.filter { $0.hasPrefix("turn:") }.map { String($0.dropFirst(5)) })
            unshown += turnsBefore.subtracting(turnsAfter).subtracting(shownLines).count
            let after = Set(try store.facts().map(\.key))
            let goneFacts = othersBefore.filter { !after.contains($0.key) }
            unshown += goneFacts.filter { f in !plan.facts.contains(f.text) && !ticked.contains("fact:" + f.key) }.count
            // another fact that went shares a source turn with the forgotten one, or came only from lines that say it
            let sources = Set(gone.rows["fact_source"]?.filter { $0[0].text == fact.key }.compactMap { $0[1].text } ?? [])
            for f in goneFacts {
                let its = Set(gone.rows["fact_source"]?.filter { $0[0].text == f.key }.compactMap { $0[1].text } ?? [])
                if its.isDisjoint(with: sources) && !(its.isSubset(of: gone.turnIds) && !its.isEmpty) && !ticked.contains("fact:" + f.key) {
                    otherFactsGone += 1; notes.append("\(i): \(f.text) went")
                }
            }
            // a copy of the fact filed from the line that says it again went too
            let refiled = try store.facts().filter { f in
                (try? store.sourceTurns(ofKey: f.key))?.allSatisfy { $0 == "y\(i)" } == true && f.text.contains(thing)
            }
            if !refiled.isEmpty { copiesLeft += 1; notes.append("\(i): refiled copy stayed: \(refiled.map(\.text))") }
            // the fact that only names the same thing stays, and the confirm said so
            if !(try store.facts().contains { $0.text.contains("Lindenfold") }) { notes.append("\(i): other fact went") }
            else if plan.staying.isEmpty { notes.append("\(i): staying not shown") }
            byteHits += try T.onDisk(store, c.bytes).count
        }
        #expect(saysGone >= 27, "\(saysGone)/30 \(notes)")
        #expect(namesGone <= 2, "\(namesGone)/30 \(notes)")
        #expect(otherFactsGone == 0, "\(notes)")
        #expect(unshown == 0)
        #expect(byteHits == 0)
        #expect(copiesLeft == 0, "\(notes)")
        print("forget bars: refiled copies \(refiledSeen)/30 seen, \(copiesLeft) left; says \(saysGone)/30 offered and, ticked, removed, names-only \(namesGone)/30 removed, other facts without a shared "
              + "source \(otherFactsGone), unshown \(unshown), byte hits \(byteHits)")
    }

    @Test("The confirm names what stays: the other fact and the word it mentions it by")
    func confirmNamesWhatStays() throws {
        let c = Self.cases[0]
        let clock = T.Clock(Self.noon - 9000)
        let store = try T.store(clock)
        try T.say(store, "s", c.said, at: Self.noon - 5000)
        try T.say(store, "o", c.other, at: Self.noon - 4000)
        try store.addTurn(turnId: "y", userText: c.says, replyText: "Lovely.", replyRaw: "Lovely.", at: Self.noon - 3000)
        let fact = try #require(try store.facts().first { $0.text.contains("oboe") })
        let before = try T.allRows(store)
        let plan = try #require(try store.forgetPlan(key: fact.key))
        #expect(try T.allRows(store) == before, "the plan changes nothing")
        // round 4d: the line in other words, without the whole value, is offered unticked (the second heading)
        #expect(!plan.lines.map(\.id).contains("y") && plan.maybe.contains { $0.id == "turn:y" && $0.text == c.says })
        #expect(plan.lines.first { $0.id == "s" }?.own == true)
        #expect(plan.reachesBeyond)
        #expect(plan.staying.contains { $0.contains("Lindenfold") })
        #expect(plan.name == "Ottoline")
        #expect(plan.mentions("Remind me to call Ottoline") && !plan.mentions("Remind me to call the plumber"))
        // fable-review-core MS-3 (fe54d8b): the person fact from the same sentence ("Ottoline is their cousin.") only
        // names her and her role: it stays, said, as does the fact said in another turn that only names her
        #expect(!plan.facts.contains { $0.contains("cousin") }, "\(plan.facts)")
        #expect(plan.staying.count == 2 && plan.staying.contains("Ottoline is their cousin."), "\(plan.staying)")
        #expect(MemoryScreenText.staying(plan.staying.count, name: plan.name)
                == "2 other things she remembers mention Ottoline. They stay.")
        #expect(MemoryScreenText.staying(1, name: "Ottoline") == "1 other thing she remembers mentions Ottoline. It stays.")
        #expect(MemoryScreenText.staying(2, name: "Ottoline") == "2 other things she remembers mention Ottoline. They stay.")
        #expect(MemoryScreenText.booked(reminders: 1, alarms: 0, timers: 0) == "1 reminder mentions it. It stays.")
        #expect(MemoryScreenText.booked(reminders: 2, alarms: 1, timers: 0) == "2 reminders and 1 alarm mention it. They stay.")
        #expect(MemoryScreenText.booked(reminders: 0, alarms: 0, timers: 0) == nil)
    }

    @Test("A crisis-flagged line that goes is named in the confirm, never quoted")
    func flaggedLineNotQuoted() throws {
        let c = Self.cases[1]
        let store = try T.store(T.Clock(Self.noon))
        try T.say(store, "s", c.said, at: Self.noon - 5000)
        // a line that holds the whole value with its anchor: the second heading's first group (blind round 69)
        try store.addTurn(turnId: "f", userText: "Bramwell, my cousin, is learning the bassoon at Ashcombe and practises nightly.",
                          replyText: "I'm here.", replyRaw: "I'm here.", at: Self.noon - 3000)
        try store.markFlagged(turnId: "f")
        let fact = try #require(try store.facts().first { $0.text.contains("bassoon") })
        let plan = try #require(try store.forgetPlan(key: fact.key))
        let line = try #require(plan.saysGroup.first { $0.id == "turn:f" })
        #expect(line.text == nil)
        #expect(!plan.maybe.compactMap(\.text).contains { $0.contains("practises") })
    }

    @Test("The tap removes only what the sheet showed: a learn call, a second Forget or Delete All in between removes nothing")
    func tapMatchesTheSheet() throws {
        let c = Self.cases[2]
        func fresh() throws -> (MemoryStore, MemoryFact, ForgetPlan) {
            let store = try T.store(T.Clock(Self.noon))
            try T.say(store, "s", c.said, at: Self.noon - 5000)
            let fact = try #require(try store.facts().first { $0.text.contains("harp") })
            return (store, fact, try #require(try store.forgetPlan(key: fact.key)))
        }
        // nothing changed: the tap forgets
        var (store, fact, plan) = try fresh()
        guard case .forgotten = try store.forget(key: fact.key, shown: plan) else { Issue.record("not forgotten"); return }
        #expect(try !store.facts().contains { $0.key == fact.key })
        // a line that says it lands between the sheet and the tap: nothing goes, the new plan shows it
        (store, fact, plan) = try fresh()
        try T.say(store, "late", "Quillon, my cousin, is learning the harp at Tarnwick these days.", at: Self.noon - 100)
        let before = try T.allRows(store)
        guard case .changed(let again?) = try store.forget(key: fact.key, shown: plan) else { Issue.record("removed"); return }
        #expect(try T.allRows(store) == before)
        #expect(again.lines.contains { $0.id == "late" })
        guard case .forgotten = try store.forget(key: fact.key, shown: again) else { Issue.record("not forgotten"); return }
        // a second Forget took it first
        (store, fact, plan) = try fresh()
        _ = try store.forget(key: fact.key)
        #expect(try store.forget(key: fact.key, shown: plan) == .changed(nil))
        // Delete All in between
        (store, fact, plan) = try fresh()
        _ = try store.deleteAll()
        #expect(try store.forget(key: fact.key, shown: plan) == .changed(nil))
    }
}

