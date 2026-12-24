import Foundation
import Testing
@testable import AmikaCore

/// memory-max, "knowledge, not sentences": what she keeps of a line, and what she knows from it. The answers are Python's
/// own (tools/memory_vectors.py `record_knows`), over made-up conversations.
@Suite("Knowledge, not sentences: the same as Python")
struct MemoryKnowsParityTests {
    struct Line: Decodable {
        let line: String, untold: Bool, told_in: [String], moment: Bool, they: String, as_you: String, as_they: String, shape: String
        let sorted: [MemoryJSON], asked: [String]?, someone: String, just_asks: Bool
    }
    struct Asked: Decodable { let kinds: [String], lines: [String], tell: String, keys: [String], say: [String] }
    struct Talk: Decodable { let id: String, facts: [[MemoryJSON]], today: String, known: [[MemoryJSON]], profile: [Asked] }
    struct Table: Decodable { let lines: [Line], talks: [Talk] }

    static func table() throws -> Table {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/memory/knows", withExtension: "json"))
        return try JSONDecoder().decode(Table.self, from: Data(contentsOf: url))
    }

    static func day(_ at: Double) -> MemoryDay { MemoryDay(ordinal: Int((at / 86400).rounded(.down)) + 719_163) }

    @Test("Each line: told or not, what is kept of it, turned to them, and its kind")
    func lines() throws {
        let rows = try Self.table().lines
        #expect(rows.count > 800)
        var off: [String] = []
        func check<T: Equatable>(_ what: String, _ line: String, _ mine: T, _ theirs: T) {
            if mine != theirs { off.append("\(what): \(line)\n   swift  \(mine)\n   python \(theirs)") }
        }
        for r in rows {
            check("untold", r.line, MemoryTold.untold(r.line), r.untold)
            check("told_in", r.line, MemoryTold.toldIn(r.line), r.told_in)
            check("moment", r.line, MemoryTold.ofTheMoment(r.line), r.moment)
            check("they", r.line, MemoryTold.theyLine(r.line), r.they)
            check("as_you", r.line, MemoryKnows.asYou(r.line), r.as_you)
            check("as_they", r.line, MemoryKnows.asThey(r.line), r.as_they)
            check("shape", r.line, MemoryKnows.shape(r.as_you), r.shape)
            let sorter = MemoryKnows.sorter.kind(r.line)
            check("sorter", r.line, sorter.kind, r.sorted[0].string ?? "-")
            if case .number(let sure) = r.sorted[1] { #expect(abs(sorter.sure - sure) < 1e-5, "\(r.line)") }
            check("by words", r.line, MemoryKnows.byWords(r.line), r.sorted[2].string ?? "-")
            check("asked", r.line, MemoryKnows.askedOfMe(r.line), r.asked)
            check("someone", r.line, MemoryKnows.askedOfSomeone(r.line), r.someone)
            check("just asks", r.line, MemoryKnows.justAsks(r.line), r.just_asks)
        }
        #expect(off.isEmpty, "\(off.count) off\n\(off.prefix(12).joined(separator: "\n"))")
    }

    @Test("Each conversation: what she knows from it, and what she is given when asked")
    func talks() throws {
        var off: [String] = []
        for t in try Self.table().talks {
            let facts = t.facts.map { f -> MemoryFact in
                var at = 0.0
                if case .number(let n) = f[3] { at = n }
                return MemoryFact(key: f[0].string ?? "", kind: f[1].string ?? "", text: f[2].string ?? "", at: at, eventOn: nil, person: f[4].string)
            }
            let known = MemoryKnows.knowledge(facts, dayOf: Self.day)
            let mine = known.map { [$0.kind, $0.text, $0.person ?? "-", $0.key, $0.eventOn ?? "-", $0.source, $0.told] }
            let theirs = t.known.map { $0.map { $0.string ?? "-" } }
            if mine != theirs { off.append("\(t.id)\n   swift  \(mine.filter { !theirs.contains($0) })\n   python \(theirs.filter { !mine.contains($0) })") }
            let today = try #require(facts.last.map { Self.day($0.at) } ?? MemoryDay(year: 2026, month: 11, day: 10))
            for a in t.profile {
                let got = MemoryKnows.profile(known, a.kinds, today: today, budget: 90, dayOf: Self.day)
                if got.lines != a.lines || got.tell != a.tell || got.keys != a.keys {
                    off.append("\(t.id) \(a.kinds)\n   swift  \(got)\n   python \(a.lines) \(a.tell)")
                }
                let say = MemoryKnows.spoken(known, a.kinds, today: today, dayOf: Self.day)
                if say != a.say { off.append("\(t.id) says \(a.kinds)\n   swift  \(say)\n   python \(a.say)") }
            }
        }
        #expect(off.isEmpty, "\(off.count) off\n\(off.prefix(12).joined(separator: "\n"))")
    }
}

/// The reading is kept between two askings (MemoryKnows.Kept): whatever was added, changed or taken, it says what a reading
/// from the start says. Made up.
@Suite("Knowledge, not sentences: read on from what changed")
struct MemoryKnowsKeptTests {
    static func facts() throws -> [MemoryFact] {
        var out: [MemoryFact] = []
        for t in try MemoryKnowsParityTests.table().talks.prefix(120) {
            for f in t.facts {
                var at = 0.0
                if case .number(let n) = f[3] { at = n }
                out.append(MemoryFact(key: "\(out.count):" + (f[0].string ?? ""), kind: f[1].string ?? "", text: f[2].string ?? "",
                                      at: at + Double(out.count) * 60, eventOn: nil, person: f[4].string))
            }
        }
        return out
    }

    @Test("Any note added, changed, taken or put in between: the same as read from the start")
    func same() throws {
        var facts = Array(try Self.facts().prefix(150)), r = HeadingOnePropertyTests.Rng(state: 7)
        let spare = try Self.facts().dropFirst(150), kept = MemoryKnows.Kept(), day = MemoryKnowsParityTests.day
        #expect(kept.knowledge(facts, dayOf: day) == MemoryKnows.knowledge(facts, dayOf: day))
        for step in 0..<24 {
            let at = r.int(facts.count), other = r.pick(Array(spare))
            switch step % 4 {
            case 0: facts.append(other)
            case 1: facts.remove(at: at)
            case 2: facts[at].text = other.text
            default: facts.insert(other, at: at)
            }
            #expect(kept.knowledge(facts, dayOf: day) == MemoryKnows.knowledge(facts, dayOf: day), "step \(step)")
        }
        #expect(kept.knowledge([], dayOf: day).isEmpty)
    }

    @Test("One more note reads one note, not all of them; a Forget of a late one reads few")
    func few() throws {
        var facts = Array(try Self.facts().prefix(150))
        let kept = MemoryKnows.Kept(), day = MemoryKnowsParityTests.day, last = facts.removeLast()
        _ = kept.knowledge(facts, dayOf: day)
        #expect(kept.lastRead == 149)
        _ = kept.knowledge(facts + [last], dayOf: day)
        #expect(kept.lastRead == 1)
        _ = kept.knowledge(facts, dayOf: day)
        #expect(kept.lastRead < 32)
    }
}

/// Lines no rule reads are sorted by their words (kind_words.txt, tools/kind_words.py). Made up.
@Suite("Knowledge, not sentences: the words that sort what no rule reads")
struct MemoryKindWordsTests {
    @Test("Without the word list nothing is sorted, and nothing fails")
    func missing() {
        let none = MemoryKnows.Sorter(nil), gone = MemoryKnows.Sorter(URL(fileURLWithPath: "/nowhere/kind_words.txt"))
        for sorter in [none, gone] {
            #expect(sorter.kind("Your shifts at the bakery start at four.").kind.isEmpty)
            #expect(MemoryKnows.sorted("Your shifts at the bakery start at four.", sorter).isEmpty)
        }
        #expect(MemoryKnows.sorter.at.count > 7000)
    }

    @Test("Another person's thing is never sorted as theirs, and a wish is no liking",
          arguments: ["Jory drives a lorry.", "Jory works nights at the bakery.", "You'd love a coffee."])
    func notTheirs(_ line: String) {
        #expect(["", "person"].contains(MemoryKnows.byWords(line)), "\(MemoryKnows.byWords(line))")
    }
}

/// "What do you know about me?" on her store, and an older build's memory read the new way once. Made up.
@Suite("Knowledge, not sentences: her store")
struct MemoryKnowsStoreTests {
    typealias F = MemoryStoreForgetTests

    @Test("Asked what she knows, she is given it by kind and told to say only that; with nothing, she says so")
    func askedWhatSheKnows() throws {
        let store = try F.store(F.Clock(F.noon))
        let none = try store.recall("What do you know about me?")
        #expect(none.facts.isEmpty && none.block().contains("not told you yet"), "\(none.block())")
        for (i, line) in ["My sister Wren keeps bees.", "I love jazz.", "I can't stand olives.", "What's the capital of Peru?",
                          "I want to learn Welsh.", "I work at a bakery."].enumerated() {
            try F.say(store, "k\(i)", line, at: F.noon - Double(9000 - i * 1000))
        }
        let all = try store.recall("What do you know about me?").block()
        for word in ["bees", "jazz", "olives", "Welsh", "bakery"] { #expect(all.contains(word), "\(word): \(all)") }
        #expect(!all.contains("Peru"), "\(all)")
        let liked = try store.recall("What do I like?").block()
        #expect(liked.contains("jazz") && !liked.contains("olives") && !liked.contains("bakery"), "\(liked)")
    }

    @Test("An older build's rows are read the new way once: questions go, a guessed he is they, what they kept themselves stays")
    func migration() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("told-\(UUID().uuidString).sqlite3")
        func open() throws -> MemoryStore { try MemoryStore(path: path, clock: { F.noon }, zone: BrainMemoryStoreTests.zone) }
        var store = try open()
        try store.addTurn(turnId: "a", userText: "Is jazz hard to play?", replyText: "Mm.", replyRaw: "Mm.", at: F.noon - 500)
        try store.learn(key: "life:q", kind: "said", text: "Is jazz hard to play?", at: F.noon - 500)
        try store.learn(key: "life:m", kind: "said", text: "He's a potter, my brother. What's a kiln?", at: F.noon - 400)
        try store.learn(key: "home", kind: "fact", text: "He lives in Leeds.", at: F.noon - 300)
        _ = try store.write("INSERT INTO facts (key, kind, text, at, turn_id, sure) VALUES ('learned:j', 'learned', 'He is interested in jazz.', ?, 'a', 'suspected')",
                            [.real(F.noon - 500)])
        _ = try store.write("INSERT INTO facts (key, kind, text, at, turn_id, sure) VALUES ('learned:k', 'learned', 'He plays the piano.', ?, 'a', 'confirmed')",
                            [.real(F.noon - 500)])
        _ = try store.write("DELETE FROM meta WHERE name = 'told'")
        store.close()
        store = try open()
        #expect(try store.facts().map(\.text).sorted() == ["He's a potter, my brother.", "They live in Leeds.", "They play the piano."])
        // once: a row written after it is left as it is
        try store.learn(key: "life:z", kind: "said", text: "Is the tide in?", at: F.noon - 100)
        store.close()
        store = try open()
        #expect(try store.facts().contains { $0.text == "Is the tide in?" })
        store.close()
    }
}
