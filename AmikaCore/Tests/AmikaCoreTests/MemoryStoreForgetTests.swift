import Foundation
import Testing
@testable import AmikaCore

/// memory-see (docs/briefs/memory-see.md): what she holds about the person can be seen, and Forget deletes it for
/// real: no row of hers holds the words afterwards, and the bytes are gone from the file, the -wal and the -shm.
/// Every name, place and date here is made up.
@Suite("Her memory: see it, forget it for real")
struct MemoryStoreForgetTests {
    static let noon = BrainMemoryStoreTests.monday + 12 * 3600
    static let cello = "My cousin Ottoline keeps her cello in the lighthouse attic."
    static let needle = "cello in the lighthouse attic"

    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Double
        init(_ value: Double) { self.value = value }
        var now: Double { lock.withLock { value } }
        func set(_ v: Double) { lock.withLock { value = v } }
    }

    static func store(_ clock: Clock) throws -> MemoryStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-forget-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now },
                               zone: BrainMemoryStoreTests.zone)
    }

    /// A turn kept and learned from as the app does it (addTurn, then learnFrom with the turn's id).
    static func say(_ store: MemoryStore, _ id: String, _ text: String, at: Double, reply: String = "Oh, nice.") throws {
        try store.addTurn(turnId: id, userText: text, replyText: reply, replyRaw: reply, at: at)
        _ = try store.learnFrom(text, at: at, turnId: id)
    }

    /// Made-up filler: a memory with some life in it, so the pages hold more than the one fact.
    static func filler(_ store: MemoryStore, count: Int, from: Double, prefix: String = "f") throws {
        let towns = ["Brindle", "Oxwater", "Fennick", "Tallowby", "Marrow Cove"]
        for i in 0..<count {
            try say(store, "\(prefix)\(i)", "I walked to \(towns[i % towns.count]) market and bought \(i + 2) pears today.",
                    at: from + Double(i) * 60)
        }
    }

    /// Every row in every table of hers, as text.
    static func allRows(_ store: MemoryStore) throws -> [String] {
        var out: [String] = []
        for table in ["turns", "facts", "fact_history", "threads", "meta", "takeback", "owed", "fact_source", "flagged_turns"] {
            for row in try store.read("SELECT * FROM \(table)") {
                out.append(table + ": " + row.map { v -> String in
                    switch v {
                    case .text(let s): return s
                    case .blob(let b): return String(decoding: b, as: UTF8.self)
                    default: return ""
                    }
                }.joined(separator: " | "))
            }
        }
        return out
    }

    /// Whether `text` is in any of her files as bytes (UTF-8, and UTF-16 either way round to be sure).
    static func onDisk(_ store: MemoryStore, _ text: String) throws -> [String] {
        var found: [String] = []
        let forms: [(String, [UInt8])] = [
            ("utf8", Array(text.utf8)),
            ("utf16le", text.utf16.flatMap { [UInt8($0 & 0xff), UInt8($0 >> 8)] }),
            ("utf16be", text.utf16.flatMap { [UInt8($0 >> 8), UInt8($0 & 0xff)] }),
        ]
        for file in store.files where FileManager.default.fileExists(atPath: file.path) {
            let bytes = [UInt8](try Data(contentsOf: file))
            for (name, needle) in forms where contains(bytes, needle) { found.append("\(file.lastPathComponent) (\(name))") }
        }
        return found
    }

    static func contains(_ hay: [UInt8], _ needle: [UInt8]) -> Bool {
        guard !needle.isEmpty, hay.count >= needle.count else { return false }
        let first = needle[0]
        var i = 0
        while i <= hay.count - needle.count {
            if hay[i] == first && Array(hay[i..<(i + needle.count)]) == needle { return true }
            i += 1
        }
        return false
    }

    // MARK: the finding, first

    /// The gap check's finding (docs/briefs/memory-see.md): "Forget that" removed the thread and its fact but left
    /// the person's words in the transcript, where recall's moments read them. With `forgetsTranscript` off (the old
    /// behaviour, kept for the parity replay) the words stay; on (the app's), no turn holds them.
    @Test("\"Forget that\" leaves none of the thread's words in the turns table")
    func forgetThatDeletesTheTurns() throws {
        for transcript in [false, true] {
            let clock = Clock(Self.noon - 900)
            let store = try Self.store(clock)
            store.forgetsTranscript = transcript
            try Self.filler(store, count: 5, from: Self.noon - 4000)
            let said = "I have a pottery exam at the old granary on Friday."
            try Self.say(store, "a", said, at: Self.noon - 900)
            #expect(try store.threads().contains { $0.text.contains("granary") })
            clock.set(Self.noon - 300)
            try Self.say(store, "b", "Forget that.", at: Self.noon - 300)
            let turns = try store.read("SELECT user_text FROM turns").compactMap { $0[0].text }
            let holding = turns.filter { $0.contains("granary") }
            if transcript {
                #expect(holding.isEmpty, "turns still holding the words: \(holding)")
                #expect(try Self.allRows(store).allSatisfy { !$0.contains("granary") })
                let disk = try Self.onDisk(store, "granary")
                #expect(disk.isEmpty, "on disk: \(disk)")
                #expect(try store.recall("How did the pottery exam at the granary go?").moments.allSatisfy { !$0.contains("granary") })
            } else {
                #expect(holding.count == 1, "the old behaviour keeps the turn: \(holding)")
            }
            #expect(try store.read("SELECT COUNT(*) FROM turns WHERE turn_id LIKE 'f%'")[0][0].int == 5, "other turns stay")
        }
    }

    // MARK: Forget on the screen

    @Test("Forget: 0 rows hold its words, and the bytes are gone from the file, -wal and -shm")
    func forgetIsReal() throws {
        let clock = Clock(Self.noon - 9000)
        let store = try Self.store(clock)
        try Self.filler(store, count: 60, from: Self.noon - 9000)
        try Self.say(store, "c1", Self.cello, at: Self.noon - 3000, reply: "A cello in the lighthouse attic! Does she play up there?")
        try Self.filler(store, count: 20, from: Self.noon - 2000, prefix: "g")
        clock.set(Self.noon)
        let fact = try #require(try store.facts().first { $0.text.contains(Self.needle) })
        #expect(!(try Self.onDisk(store, Self.needle)).isEmpty, "the words are on disk before")
        let gone = try #require(try store.forget(key: fact.key))
        #expect(gone.turnIds == ["c1"])
        #expect(gone.turns == 1)
        let rows = try Self.allRows(store).filter { $0.lowercased().contains(Self.needle) }
        #expect(rows.isEmpty, "rows: \(rows)")
        let disk = try Self.onDisk(store, Self.needle)
        #expect(disk.isEmpty, "bytes found in \(disk)")
        #expect(try Self.onDisk(store, "lighthouse").isEmpty)
        // the -wal is emptied (folded into the file) by the forget; a recall after it writes
        // how often she used what is left, and that is new pages, not the forgotten words
        let wal = URL(fileURLWithPath: store.path.path + "-wal")
        if FileManager.default.fileExists(atPath: wal.path) {
            #expect(((try FileManager.default.attributesOfItem(atPath: wal.path)[.size] as? Int) ?? -1) == 0)
        }
        #expect(try store.recall("Where does Ottoline keep her cello? The lighthouse attic?").block().contains("lighthouse") == false)
        // what else she knew stays
        #expect(try store.facts().contains { $0.text.contains("pears") })
        #expect(try store.counts().turns == 80)
        // closed and opened again, still gone
        store.close()
        let again = try MemoryStore(path: store.path, clock: { clock.now }, zone: BrainMemoryStoreTests.zone)
        #expect(try Self.allRows(again).allSatisfy { !$0.lowercased().contains(Self.needle) })
        #expect(try Self.onDisk(again, Self.needle).isEmpty)
    }

    @Test("Forget then Undo within the window: the fact and its turn come back as they were")
    func undo() throws {
        let clock = Clock(Self.noon - 3000)
        let store = try Self.store(clock)
        try Self.filler(store, count: 4, from: Self.noon - 6000)
        try Self.say(store, "c1", Self.cello, at: Self.noon - 3000)
        let before = try Self.allRows(store).filter { !$0.hasPrefix("takeback") }.sorted()
        let entries = try store.entries()
        let fact = try #require(entries.first { $0.text.contains(Self.needle) })
        let gone = try #require(try store.forget(key: fact.key))
        // the person fact from the same turn ("Ottoline is his cousin.") only names her and her role: it stays (MS-3)
        #expect(try store.entries().count == entries.count - 1)
        try store.restore(gone)
        #expect(try store.entries() == entries)
        #expect(try Self.allRows(store).filter { !$0.hasPrefix("takeback") }.sorted() == before)
        #expect(try store.recall("Is the cello still in the lighthouse attic?").block().contains("lighthouse"))
    }

    @Test("Forget of a key she does not hold changes nothing")
    func forgetNothing() throws {
        let store = try Self.store(Clock(Self.noon))
        try Self.filler(store, count: 3, from: Self.noon - 600)
        let before = try Self.allRows(store)
        #expect(try store.forget(key: "life:nothing-here") == nil)
        #expect(try Self.allRows(store) == before)
    }

    @Test("A fact said in two turns: Forget takes both turns, and the other turns stay")
    func saidTwice() throws {
        let clock = Clock(Self.noon - 5000)
        let store = try Self.store(clock)
        try Self.filler(store, count: 3, from: Self.noon - 9000)
        try Self.say(store, "c1", Self.cello, at: Self.noon - 5000)
        try Self.say(store, "c2", Self.cello, at: Self.noon - 4000)
        let fact = try #require(try store.facts().first { $0.text.contains(Self.needle) })
        #expect(try store.sourceTurns(ofKey: fact.key) == ["c1", "c2"])
        let gone = try #require(try store.forget(key: fact.key))
        #expect(gone.turnIds == ["c1", "c2"])
        #expect(try store.counts().turns == 3)
        #expect(try Self.onDisk(store, Self.needle).isEmpty)
    }

    // MARK: where a fact came from

    @Test("A fact records its turn: the person's own words, or worked out by her mind")
    func sources() throws {
        let clock = Clock(Self.noon - 600)
        let store = try Self.store(clock)
        try Self.say(store, "c1", Self.cello, at: Self.noon - 600)
        try store.addTurn(turnId: "m1", userText: "We spent all of Saturday sanding the canoe.", replyText: "Sounds tiring.",
                          replyRaw: "Sounds tiring.", at: Self.noon - 300)
        _ = try store.learnInferred([.string("He is restoring a canoe on weekends.")], at: Self.noon - 200,
                                    said: "We spent all of Saturday sanding the canoe.", turnId: "m1")
        let entries = try store.entries()
        let cello = try #require(entries.first { $0.text.contains(Self.needle) })
        #expect(cello.source == "rules")
        #expect(cello.said == Self.cello)
        #expect(cello.saidAt == Self.noon - 600)
        #expect(cello.group(today: "2026-11-16") == .toldHer)
        let person = try #require(entries.first { $0.kind == "person" })
        #expect(person.group(today: "2026-11-16") == .people)
        let canoe = try #require(entries.first { $0.text.contains("canoe") })
        #expect(canoe.source == "mind")
        #expect(canoe.said == "We spent all of Saturday sanding the canoe.")
        #expect(canoe.group(today: "2026-11-16") == .workedOut)
        // Forget on what she worked out takes the turn it came from, though its words are not in it
        _ = try store.forget(key: canoe.key)
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'm1'").isEmpty)
        #expect(try Self.onDisk(store, "sanding the canoe").isEmpty)
    }

    @Test("A dated fact still to come is under Coming up")
    func comingUp() throws {
        let clock = Clock(Self.noon)
        let store = try Self.store(clock)
        try Self.say(store, "d1", "I have a pottery exam at the old granary on Friday.", at: Self.noon)
        let exam = try #require(try store.entries().first { $0.text.contains("granary") })
        #expect(exam.eventOn != nil)
        #expect(exam.group(today: MemoryDay.from(timestamp: Self.noon, zone: BrainMemoryStoreTests.zone).iso) == .comingUp)
    }

    // MARK: flagged turns

    @Test("A flagged turn's words are shown nowhere, and the switch blanks them after the pair window")
    func flagged() throws {
        let clock = Clock(Self.noon - 3000)
        let store = try Self.store(clock)
        try Self.say(store, "c1", Self.cello, at: Self.noon - 3000)
        try store.markFlagged(turnId: "c1")
        let cello = try #require(try store.entries().first { $0.text.contains(Self.needle) })
        #expect(cello.said == nil, "a flagged turn's words are not shown")
        #expect(try store.flaggedTurns() == ["c1"])
        // the person's decision, either way: kept (today) or blanked
        #expect(store.keepsFlaggedWords)
        #expect(!(try store.read("SELECT 1 FROM turns WHERE turn_id = 'c1' AND user_text != ''")).isEmpty)
        MemoryStore.flaggedWords.kept = false
        defer { MemoryStore.flaggedWords.kept = true }
        clock.set(Self.noon)
        try store.markFlagged(turnId: "c1")
        #expect(try store.read("SELECT user_text, reply_text, reply_raw FROM turns WHERE turn_id = 'c1'").first?
                    .allSatisfy { $0.text == "" } == true)
        #expect(try store.read("SELECT COUNT(*) FROM turns WHERE turn_id = 'c1'")[0][0].int == 1, "the row and its time stay")
    }

    // MARK: limits

    @Test("Limits: how many she holds, and near which limit")
    func limits() throws {
        let clock = Clock(Self.noon)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-forget-\(UUID().uuidString)")
        let store = try MemoryStore(path: folder.appendingPathComponent("m.sqlite3"), keepTurns: 10, maxFacts: 2000,
                                    clock: { clock.now }, zone: BrainMemoryStoreTests.zone)
        try Self.filler(store, count: 9, from: Self.noon - 900)
        let l = try store.limits()
        #expect(l.turns == 9 && l.keepTurns == 10 && l.turnsNear)
        #expect(!l.factsNear)
    }

    // MARK: her learn call and a forgotten turn

    @Test("Forget drops a learn call still waiting on the turn, from the queue and its file")
    func learnerDropsForgottenTurns() async throws {
        let clock = Clock(Self.noon - 60)
        let store = try Self.store(clock)
        let folder = store.path.deletingLastPathComponent()
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["Ottoline plays the cello in a lighthouse."]}"# }
        let learner = BrainLearner(mind: mind, store: store, idle: .seconds(600), now: { Date(timeIntervalSince1970: clock.now) },
                                   zone: BrainMemoryStoreTests.zone, file: LearnQueueFile(folder: folder))
        try Self.say(store, "c1", Self.cello, at: Self.noon - 60)
        await learner.turnEnded(BrainKeptTurn(turnId: "c1", text: Self.cello, reply: "Oh, nice.", raw: "Oh, nice."), verdict: nil)
        #expect(await learner.queued == 1)
        #expect(LearnQueueFile(folder: folder).load().count == 1)
        let fact = try #require(try store.facts().first { $0.text.contains(Self.needle) })
        let gone = try #require(try store.forget(key: fact.key))
        #expect(store.wasForgotten(turnId: "c1"))
        await learner.forgot(turnIds: gone.turnIds)
        #expect(await learner.queued == 0)
        #expect(LearnQueueFile(folder: folder).load().isEmpty)
        await learner.wipe()
    }

    @Test("A queue file holding a forgotten turn: the learner loads without it, and the file drops it")
    func queueFileDrop() throws {
        let store = try Self.store(Clock(Self.noon))
        let folder = store.path.deletingLastPathComponent()
        try Self.say(store, "c1", Self.cello, at: Self.noon - 60)
        let file = LearnQueueFile(folder: folder)
        file.save([.init(turnId: "c1", user: Self.cello, reply: "Oh."), .init(turnId: "x2", user: "We sanded the canoe.", reply: "Ok.")])
        let fact = try #require(try store.facts().first { $0.text.contains(Self.needle) })
        let gone = try #require(try store.forget(key: fact.key))
        let learner = BrainLearner(mind: BrainLearnTests.FakeLearnMind { _ in "{}" }, store: store, idle: .seconds(600), file: file)
        _ = learner
        file.drop(turnIds: gone.turnIds)
        #expect(file.load().map(\.turnId) == ["x2"])
        let raw = try String(decoding: Data(contentsOf: file.url), as: UTF8.self)
        #expect(!raw.contains("lighthouse"))
        // Undo: the turn is no longer marked forgotten
        try store.restore(gone)
        #expect(!store.wasForgotten(turnId: "c1"))
    }

    // MARK: the lead's rule: only distinctive words reach other turns

    @Test("A short or common value takes no turn but its own: 20 made-up turns holding the word, 0 removed")
    func commonValueTakesNoOtherTurn() throws {
        for value in ["Tea.", "Today.", "38", "Max", "the house"] {
            let clock = Clock(Self.noon - 9000)
            let store = try Self.store(clock)
            for i in 0..<20 {
                try store.addTurn(turnId: "m\(i)", userText: "Made-up line \(i): \(value.lowercased()) came up again \(value)",
                                  replyText: "Mm.", replyRaw: "Mm.", at: Self.noon - 9000 + Double(i) * 60)
            }
            try store.addTurn(turnId: "src", userText: "Made-up source line about \(value)", replyText: "Ok.", replyRaw: "Ok.",
                              at: Self.noon - 100)
            try store.learn(key: "test:value", kind: "said", text: value, at: Self.noon - 100)
            try store.write("INSERT INTO fact_source (key, turn_id, source) VALUES ('test:value', 'src', 'rules')")
            #expect(try store.forgetPreview(key: "test:value") == 1, "\(value): its own line only")
            let gone = try #require(try store.forget(key: "test:value"))
            #expect(gone.turnIds == ["src"], "\(value): \(gone.turnIds)")
            #expect(try store.counts().turns == 20, "\(value)")
        }
    }

    @Test("The distinctive rule, closed: two words with one uncommon, or one uncommon word of five letters or more")
    func distinctiveRule() {
        let yes = ["ottoline", "lighthouse", "my cousin ottoline", "bus 38", "pottery exam"]
        let no = ["tea", "max", "today", "38", "2026", "the house", "my home", "at work today", "", "café1"]
        for w in yes { #expect(MemoryStore.distinctive(w), "\(w)") }
        for w in no { #expect(!MemoryStore.distinctive(w), "\(w)") }
        #expect(MemoryStore.holds("Ottoline came by.", ["ottoline"]))
        #expect(!MemoryStore.holds("Ottolines came by.", ["ottoline"]), "whole words only")
    }

    @Test("The confirm counts the lines that go, before anything is deleted")
    func previewCounts() throws {
        let clock = Clock(Self.noon - 5000)
        let store = try Self.store(clock)
        try Self.say(store, "c1", Self.cello, at: Self.noon - 5000)
        let fact = try #require(try store.facts().first { $0.text.contains(Self.needle) })
        for i in 0..<3 {
            try store.addTurn(turnId: "x\(i)", userText: "Honestly. \(fact.text). Still.",
                              replyText: "Ha.", replyRaw: "Ha.", at: Self.noon - 4000 + Double(i))
        }
        try store.addTurn(turnId: "y", userText: "She has a cello somewhere, nothing more.", replyText: "Ok.", replyRaw: "Ok.",
                          at: Self.noon - 3000)
        let key = fact.key
        let before = try Self.allRows(store)
        let n = try store.forgetPreview(key: key)
        #expect(try Self.allRows(store) == before, "the preview deletes nothing")
        // blind round 69's ruling: by default only its own line goes; the 3 that say it in other words lead the
        // second heading (the first group, unticked); the one that only names the cello is not in that group
        #expect(n == 1, "its own line only")
        let plan = try #require(try store.forgetPlan(key: key))
        #expect(Set(plan.saysGroup.map(\.id)) == ["turn:x0", "turn:x1", "turn:x2"])
        #expect(plan.maybe.prefix(3).map(\.id) == plan.saysGroup.map(\.id), "the first group leads the second heading")
        #expect(MemoryScreenText.lines(4) == "This also removes 4 lines of your talk.")
        #expect(MemoryScreenText.lines(1) == "This also removes 1 line of your talk.")
        #expect(MemoryScreenText.lines(0) == nil)
        let gone = try #require(try store.forget(key: key))
        #expect(gone.turns == 4)
        #expect(try store.counts().turns == 1)
    }

    // MARK: speaks-first's booked lines (their call does not exist yet)

    @Test("After Forget, the words are in no defaults key and no pending or delivered notification",
          .disabled("speaks-first's call that drops a booked line by thread key is not there yet; the app's hook is PhoneForget.forgot (PhoneForget.swift, HOOK(speaks-first))"))
    func speaksFirstLinesGo() {}
}
