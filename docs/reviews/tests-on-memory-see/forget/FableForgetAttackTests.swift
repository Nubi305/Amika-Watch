import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core: attacks on memory-see's delete path at its freeze (fe54d8ba). Made-up lines only. Each test
/// prints an ATTACK line with what it found; the expectations are the brief's bars.
/// Copy into memory-see's AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: attacks on Forget at the freeze", .serialized)
struct FableForgetAttackTests {
    static let now = 1_800_000_000.0
    static func store() throws -> MemoryStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("fable-attack-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { now }, zone: TimeZone(identifier: "UTC")!)
    }
    static func say(_ s: MemoryStore, _ id: String, _ text: String, _ at: Double, reply: String = "Mm, I see.") throws {
        try s.addTurn(turnId: id, userText: text, replyText: reply, replyRaw: reply, at: at)
        _ = try s.learnFrom(text, at: at, turnId: id)
    }
    static func filler(_ s: MemoryStore, _ n: Int) throws {
        for i in 0..<n { try say(s, "fill\(i)", "The bus to Quellby was \(i + 3) minutes late again.", now - 80_000 + Double(i) * 60) }
    }
    static func rowsHolding(_ s: MemoryStore, _ needle: String) throws -> [String] {
        var out: [String] = []
        for table in ["turns", "facts", "fact_history", "threads", "meta", "takeback", "owed", "fact_source", "flagged_turns", "forgotten_turns"] {
            for row in try s.read("SELECT * FROM \(table)") {
                let text = row.map { v -> String in
                    switch v { case .text(let t): return t; case .blob(let b): return String(decoding: b, as: UTF8.self); default: return "" }
                }.joined(separator: " | ")
                if text.lowercased().contains(needle.lowercased()) { out.append("\(table): \(text.prefix(90))") }
            }
        }
        return out
    }
    static func onDisk(_ s: MemoryStore, _ needle: String) -> [String] {
        s.files.filter { (FileManager.default.contents(atPath: $0.path) ?? Data()).range(of: Data(needle.utf8)) != nil }.map(\.lastPathComponent)
    }
    static func key(_ s: MemoryStore, holding: String) throws -> String? {
        try s.facts().first { $0.text.lowercased().contains(holding.lowercased()) }?.key
    }

    /// Short, common-word facts said twice: the second saying is neither a source by id nor found by distinctive words.
    @Test(arguments: [
        ["I like tea.", "like tea"], ["I love jazz.", "love jazz"], ["My dog is called Rex.", "Rex"], ["I live in Hull.", "Hull"],
        ["I was born in 1990.", "1990"], ["I hate peas.", "hate peas"], ["My cat is Mo.", "Mo."], ["I work at Arla.", "Arla"],
    ])
    func aShortFactSaidTwiceIsWhollyForgotten(_ c: [String]) throws {
        let s = try Self.store(); defer { s.close() }
        try Self.filler(s, 6)
        try Self.say(s, "t1", c[0], Self.now - 5000)
        try Self.say(s, "t2", "Anyway, the weather turned.", Self.now - 4000)
        try Self.say(s, "t3", c[0], Self.now - 3000)  // said again, word for word
        guard let key = try Self.key(s, holding: c[1].replacingOccurrences(of: ".", with: "")) ?? s.facts().last?.key else {
            print("ATTACK twice \(c[0]): NO FACT"); return
        }
        let plan = try s.forgetPlan(key: key)
        _ = try s.forget(key: key)
        let rows = try Self.rowsHolding(s, c[1]), disk = Self.onDisk(s, c[0])
        print("ATTACK twice '\(c[0])': plan lines \(plan?.lines.count ?? -1); rows left \(rows.count) \(rows.prefix(2)); bytes in \(disk)")
        #expect(rows.isEmpty && disk.isEmpty)
    }

    /// The same, said once: the baseline for the test above.
    @Test(arguments: ["I like tea.", "I love jazz.", "My dog is called Rex.", "I live in Hull.", "I was born in 1990.", "I hate peas.", "My cat is Mo.", "I work at Arla."])
    func aShortFactSaidOnceIsWhollyForgotten(_ line: String) throws {
        let s = try Self.store(); defer { s.close() }
        try Self.filler(s, 6)
        try Self.say(s, "t1", line, Self.now - 5000)
        guard let key = try s.facts().last?.key else { print("ATTACK once \(line): NO FACT"); return }
        _ = try s.forget(key: key)
        let disk = Self.onDisk(s, line)
        print("ATTACK once '\(line)': facts left \(try s.facts().count); bytes in \(disk)")
        #expect(disk.isEmpty)
    }

    /// Her reply repeats his fact in her own words in a later turn; and his own later paraphrase.
    @Test func herReplyAndHisParaphraseGoToo() throws {
        let s = try Self.store(); defer { s.close() }
        try Self.filler(s, 6)
        try Self.say(s, "t1", "My cousin Thaddeus keeps bees behind the old ropeworks.", Self.now - 5000, reply: "Bees behind the ropeworks, lovely.")
        try Self.say(s, "t2", "What should I cook tonight?", Self.now - 4000, reply: "Something with honey from Thaddeus's bees at the ropeworks?")
        try Self.say(s, "t3", "Thaddeus has those bees at the ropeworks, you know.", Self.now - 3000)
        try Self.say(s, "t4", "Thaddeus rang me today.", Self.now - 2000)
        let key = try #require(try Self.key(s, holding: "ropeworks"))
        _ = try s.forget(key: key)
        let rows = try Self.rowsHolding(s, "ropeworks"), disk = Self.onDisk(s, "ropeworks")
        let t4 = try s.read("SELECT 1 FROM turns WHERE turn_id = 't4'").count
        print("ATTACK paraphrase: rows left \(rows); bytes in \(disk); the line that only names him kept \(t4 == 1)")
        #expect(rows.isEmpty && disk.isEmpty)
        #expect(t4 == 1)
    }

    /// Between the sheet and the tap: a learn call, a second Forget, Delete All, two sheets on one source turn.
    @Test func theTapRemovesOnlyWhatTheSheetShowed() throws {
        func fresh() throws -> (MemoryStore, String) {
            let s = try Self.store()
            try Self.filler(s, 4)
            try Self.say(s, "t1", "My cousin Thaddeus keeps bees behind the old ropeworks.", Self.now - 5000)
            return (s, try #require(try Self.key(s, holding: "ropeworks")))
        }
        // a) a line that says it lands between
        var (s, key) = try fresh()
        var shown = try #require(try s.forgetPlan(key: key))
        try Self.say(s, "late", "Thaddeus moved the bees from the ropeworks to the quay.", Self.now - 10)
        var out = try s.forget(key: key, shown: shown)
        var held = try s.read("SELECT 1 FROM turns WHERE turn_id IN ('t1', 'late')").count
        if case .changed(let p) = out { print("ATTACK tap a) learn between: changed, new plan lines \(p?.lines.count ?? -1), turns kept \(held) of 2") }
        else { print("ATTACK tap a) learn between: FORGOTTEN, turns kept \(held) of 2") ; Issue.record("removed what the sheet did not show") }
        s.close()
        // b) an unrelated line lands between: the tap goes through
        (s, key) = try fresh()
        shown = try #require(try s.forgetPlan(key: key))
        try Self.say(s, "late", "The kettle finally gave up.", Self.now - 10)
        out = try s.forget(key: key, shown: shown)
        if case .forgotten = out { print("ATTACK tap b) unrelated between: forgotten") } else { print("ATTACK tap b) unrelated between: CHANGED"); Issue.record("an unrelated line blocked the tap") }
        s.close()
        // c) a second Forget of the same fact
        (s, key) = try fresh()
        shown = try #require(try s.forgetPlan(key: key))
        _ = try s.forget(key: key)
        out = try s.forget(key: key, shown: shown)
        print("ATTACK tap c) second Forget: \(out == .changed(nil) ? "changed(nil)" : "OTHER")")
        #expect(out == .changed(nil))
        s.close()
        // d) Delete All between
        (s, key) = try fresh()
        shown = try #require(try s.forgetPlan(key: key))
        _ = try s.deleteAll()
        let r = Result { try s.forget(key: key, shown: shown) }
        print("ATTACK tap d) Delete All between: \(r); files left \(s.files.filter { FileManager.default.fileExists(atPath: $0.path) }.map(\.lastPathComponent))")
        s.close()
        // e) two sheets on two facts of one turn
        s = try Self.store()
        try Self.filler(s, 4)
        try Self.say(s, "t1", "My cousin Thaddeus keeps bees behind the old ropeworks. My sister Leocadia teaches fencing in Marrowgate.", Self.now - 5000)
        try Self.say(s, "t2", "Leocadia won a fencing medal in Marrowgate.", Self.now - 4000)
        let a = try Self.key(s, holding: "ropeworks"), b = try Self.key(s, holding: "fencing")
        if let a, let b, a != b {
            let planA = try #require(try s.forgetPlan(key: a)), planB = try #require(try s.forgetPlan(key: b))
            let first = try s.forget(key: a, shown: planA)
            let factsAfterA = try s.facts().map(\.text)
            let second = try s.forget(key: b, shown: planB)
            var secondSays = "other"
            if case .changed(let p) = second { secondSays = "changed(\(p == nil ? "nil" : "plan"))" } else if case .forgotten = second { secondSays = "forgotten" }
            var firstSays = "changed"; if case .forgotten = first { firstSays = "forgotten" }
            print("ATTACK tap e) two sheets: A \(firstSays), sheet A listed facts \(planA.facts.count) lines \(planA.lines.count); after A facts \(factsAfterA.count); B's tap \(secondSays); "
                  + "fencing rows left \(try Self.rowsHolding(s, "fencing").count); t2 kept \(try s.read("SELECT 1 FROM turns WHERE turn_id = 't2'").count)")
        } else { print("ATTACK tap e) two sheets: keys \(String(describing: a)) \(String(describing: b)) — not two facts") }
        s.close()
        held = 0
    }

    /// Undo after other things happened: a new line, Delete All.
    @Test func undoAfterDeleteAllBringsNothingBack() throws {
        let s = try Self.store(); defer { s.close() }
        try Self.filler(s, 4)
        try Self.say(s, "t1", "My cousin Thaddeus keeps bees behind the old ropeworks.", Self.now - 5000)
        let k = try #require(try Self.key(s, holding: "ropeworks"))
        let gone = try #require(try s.forget(key: k))
        _ = try s.deleteAll()
        let r = Result { try s.restore(gone) }
        let facts = (try? s.facts().count) ?? -1
        print("ATTACK undo after Delete All: restore \(r); facts now \(facts); bytes in \(Self.onDisk(s, "ropeworks"))")
        #expect(facts <= 0, "Undo put a forgotten fact back after Delete All")
    }

    /// The list after Delete All, and what the side tables keep.
    @Test func afterDeleteAllTheListIsEmptyAndNothingIsLeft() throws {
        let s = try Self.store(); defer { s.close() }
        try Self.filler(s, 4)
        try Self.say(s, "t1", "My cousin Thaddeus keeps bees behind the old ropeworks.", Self.now - 5000)
        try s.markFlagged(turnId: "fill1")
        let k = try #require(try Self.key(s, holding: "ropeworks"))
        _ = try s.forget(key: k)
        _ = try s.deleteAll()
        let entries = try s.entries().count
        let side = try ["fact_source", "flagged_turns", "forgotten_turns"].map { "\($0) \(try s.read("SELECT COUNT(*) FROM \($0)").first?[0].int ?? -1)" }
        print("ATTACK after Delete All: entries \(entries); \(side); wasForgotten(t1) \(s.wasForgotten(turnId: "t1"))")
        #expect(entries == 0)
    }

    /// A flagged turn's words: on no screen, in no plan, in no card.
    @Test func aFlaggedTurnsWordsAreShownNowhere() throws {
        let s = try Self.store(); defer { s.close() }
        try Self.filler(s, 4)
        try Self.say(s, "t1", "My cousin Thaddeus keeps bees behind the old ropeworks.", Self.now - 500)
        try s.markFlagged(turnId: "t1")
        let entry = try s.entries().first { $0.text.contains("ropeworks") }
        let card = try s.keptBy(turnId: "t1")
        let plan = try entry.map { try s.forgetPlan(key: $0.key) } ?? nil
        print("ATTACK flagged: fact still listed \(entry != nil); its said words shown \(entry?.said != nil); card entries for the flagged turn \(card.count); "
              + "plan lines with words \(plan?.lines.filter { $0.text != nil }.count ?? -1) of \(plan?.lines.count ?? -1)")
        #expect(entry?.said == nil)
        #expect(card.isEmpty, "a fact from a flagged turn is offered as learned")
    }

    /// Forget, then her memory's own export imported back (an older file that still holds it).
    @Test func anOlderFileDoesNotBringItBack() throws {
        let s = try Self.store(); defer { s.close() }
        try Self.filler(s, 4)
        try Self.say(s, "t1", "My cousin Thaddeus keeps bees behind the old ropeworks.", Self.now - 5000)
        try Self.say(s, "t2", "I like tea.", Self.now - 4000)
        let snap = FileManager.default.temporaryDirectory.appendingPathComponent("fable-older-\(UUID().uuidString).sqlite3")
        try s.write("VACUUM INTO ?", [.text(snap.path)])
        let file = try Data(contentsOf: snap); try? FileManager.default.removeItem(at: snap)
        let k = try #require(try Self.key(s, holding: "ropeworks"))
        _ = try s.forget(key: k)
        if let k = try Self.key(s, holding: "tea") { _ = try s.forget(key: k) }
        _ = try s.importMemory(opened: file, replacing: true)
        let rows = try Self.rowsHolding(s, "ropeworks"), tea = try Self.rowsHolding(s, "like tea")
        print("ATTACK older file: ropeworks rows \(rows.count) \(rows.prefix(2)); tea rows \(tea.count) \(tea.prefix(2)); bytes \(Self.onDisk(s, "ropeworks"))")
        #expect(rows.isEmpty && tea.isEmpty)
    }
}
