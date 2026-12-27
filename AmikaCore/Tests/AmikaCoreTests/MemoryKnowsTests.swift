import Foundation
import Testing
@testable import AmikaCore

/// memory-max, "knowledge, not sentences": what she keeps of a line, and what she knows from it. The answers are Python's
/// own (tools/memory_vectors.py `record_knows`), over made-up conversations.
@Suite("Knowledge, not sentences: the same as Python")
struct MemoryKnowsParityTests {
    struct Line: Decodable {
        let line: String, untold: Bool, told_in: [String], told_after: [String], moment: Bool, they: String, as_you: String, as_they: String, shape: String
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
            check("told after an order", r.line, MemoryTold.toldIn(r.line, afterOrder: true), r.told_after)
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
        for t in try MemoryKnowsParityTests.table().talks.prefix(300) {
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
        #expect(try store.facts().map(\.text).sorted() == ["He's a potter, my brother.", "They live in Leeds."])
        // once: a row written after it is left as it is
        try store.learn(key: "life:z", kind: "said", text: "Is the tide in?", at: F.noon - 100)
        store.close()
        store = try open()
        #expect(try store.facts().contains { $0.text == "Is the tide in?" })
        store.close()
    }
}

/// A talk about one alarm (by the shape of one on the person's phone, build 51; made up): questions, orders and complaints about
/// her, and what she answered. None of it is a fact of theirs. The twin of test_memory_knows.py.
@Suite("Knowledge, not sentences: what is said to her about what she does")
struct MemoryKnowsHerTests {
    static let start = 1_796_126_400.0  // 1 December 2026, noon
    func open(_ name: String = UUID().uuidString) throws -> MemoryStore {
        try MemoryStore(path: FileManager.default.temporaryDirectory.appendingPathComponent("her-\(name).sqlite3"), clock: { Self.start },
                        zone: BrainMemoryStoreTests.zone)
    }

    @Test("A talk about what she does leaves nothing learned", arguments: [
        ["can you set an alarm for 7", "why did you set it for 7 pm", "I said seven in the morning", "did you change it?",
         "why do you always get it wrong", "just wake me up at 7 tomorrow", "that's not what I asked for"],
        ["Set me an alarm for half six.", "Do you hate alarms or something?", "You never listen to me.", "Is there a way to have two alarms?",
         "No, cancel that one and make a new one", "you didn't do what I asked", "I need you to be smarter"],
        ["you got my alarm wrong again", "I don't like how you answer", "I hate when you do that", "I'm sick of repeating myself",
         "I hate this one", "I'm tired of your excuses", "I'd be lost without you", "because yesterday you told me the opposite"],
        ["play the playlist I made", "how many have I got", "the one called Sunday", "from now on ask me first", "nothing after ten, ever",
         "move it to the 12th", "add milk to my list", "and bin bags", "the alarm didn't go off", "I can't see it anywhere"],
    ])
    func alarm(_ talk: [String]) throws {
        let store = try open()
        defer { store.close() }
        for (i, said) in talk.enumerated() {
            let at = Self.start + 60 * Double(i), reply = "You always set your alarms at night, and you hate mornings."
            try store.addTurn(turnId: "t\(i)", userText: said, replyText: reply, replyRaw: reply, at: at)
            _ = try store.learnFrom(said, at: at, turnId: "t\(i)")
        }
        #expect(try store.facts().map(\.text) == [])
    }

    @Test("What is told beside an order is still kept", arguments: [
        ("set an alarm for 6, I start work early on Mondays", "You start work early on Mondays."), ("I always set two alarms", "You always set two alarms."),
        ("I'm coeliac so check the cereal", "You're coeliac."), ("You know my cat Pretzel? He ate a sock", "Your cat Pretzel."),
        ("I hate it when my neighbour drills at night", "You hate it when your neighbour drills at night."), ("I play the cello every Sunday", "You play the cello every Sunday."),
    ])
    func beside(_ said: String, _ known: String) throws {
        let store = try open()
        defer { store.close() }
        _ = try store.learnFrom("set an alarm for 6", at: Self.start - 60)
        _ = try store.learnFrom(said, at: Self.start)
        let all = MemoryKnows.knowledge(try store.facts(), dayOf: { MemoryDay(ordinal: Int(($0 / 86400).rounded(.down)) + 719_163) }).map(\.text)
        #expect(all.contains(known), "\(all)")
    }

    @Test("What only looks like an order is kept whole", arguments: [
        "went in to clear my stuff out for the refit and they've given me a new locker, so before I forget the code on mine is 4471, and typical me I wrote it on my hand",
        "my birthday's the 17th of november, I say this early so there's no excuse about cake", "there's a drip somewhere and I can't find it",
        "Book club meets on the 12th.", "half marathon", "couch to 5k", "off to pottery", "My weekends are so boring.", "Read 40 pages",
        "note that the dentist moved my appointment to the 22nd", "My sister's friend was so rude to me today.", "Too much cake at the pool.",
    ])
    func looksLike(_ said: String) { #expect(MemoryTold.toldIn(said) == [said]) }

    @Test("A memory from before loses what was never told, however sure she had grown of it")
    func upgraded() throws {
        let name = UUID().uuidString
        var store = try open(name)
        _ = try store.write("UPDATE meta SET value = '1' WHERE name = 'told'")
        for (turn, said) in [("a", "set an alarm for 6, I start work early"), ("b", "why do you hate alarms"), ("c", "I love jazz")] {
            try store.addTurn(turnId: turn, userText: said, replyText: "", replyRaw: "", at: Self.start)
        }
        let rows: [(String, String, String, String?, String)] = [
            ("learned:1", "learned", "He sets his alarms in the evening.", "a", "confirmed"), ("learned:2", "learned", "He has a lasting dislike of alarms.", "b", "suspected"),
            ("learned:3", "learned", "He loves jazz.", "c", "suspected"), ("learned:4", "learned", "He likes boats.", "gone", "confirmed"),
            ("learned:5", "learned", "They are left handed.", nil, "confirmed"), ("likes:x", "said", #"They said: "I hate when you do that""#, "b", "confirmed"),
            ("likes:y", "said", #"They said: "I love jazz""#, "c", "confirmed"),
        ]
        for r in rows {
            _ = try store.write("INSERT INTO facts (key, kind, text, at, turn_id, sure) VALUES (?, ?, ?, ?, ?, ?)",
                                [.text(r.0), .text(r.1), .text(r.2), .real(Self.start), r.3.map { .text($0) } ?? .null, .text(r.4)])
        }
        store.close()
        store = try open(name)
        defer { store.close() }
        #expect(try store.facts().map(\.text).sorted() == ["They are left handed.", "They love jazz.", #"They said: "I love jazz""#])
    }
}
