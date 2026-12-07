import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core: the harness for memory-see's delete path (Forget, Undo, Fix). PREPARED BEFORE THE FREEZE: the
/// five calls under "the adapter" are bound to memory-see's API when its sha arrives (MemoryStore.forget(key:),
/// forgetPreview(key:), restore, fix(key:text:), entries()); nothing else changed.
/// The set: forget_sets.json (sets.py), path in AMIKA_FORGET_SETS. Made-up text only.
/// Copy into memory-see's AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: Forget, Undo and Fix over 30 made-up stores", .serialized,
       .enabled(if: ProcessInfo.processInfo.environment["AMIKA_FORGET_SETS"] != nil))
struct FableForgetHarness {
    struct Turn: Decodable { let id: String, cls: String, who: String, user: String, reply: String }
    struct Fix: Decodable {
        let line: String, old: String, new: String, ask: String
        init(from decoder: Decoder) throws {
            var c = try decoder.unkeyedContainer()
            line = try c.decode(String.self); old = try c.decode(String.self)
            new = try c.decode(String.self); ask = try c.decode(String.self)
        }
    }
    struct Case: Decodable { let n: Int, shape: String, fact: String, needles: [String], keep: [String], fix: Fix?, turns: [Turn] }

    static let cases: [Case] = {
        guard let path = ProcessInfo.processInfo.environment["AMIKA_FORGET_SETS"],
              let data = FileManager.default.contents(atPath: path) else { return [] }
        return (try? JSONDecoder().decode([Case].self, from: data)) ?? []
    }()
    static let now = 1_800_000_000.0

    /// The store as the app would have filled it: every turn kept, his words learned from, in the order said.
    static func build(_ c: Case, _ home: URL) throws -> MemoryStore {
        let file = home.appendingPathComponent("s\(c.n)/memory.sqlite3")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        var at = now - 86_400
        let store = try MemoryStore(path: file, clock: { now }, zone: TimeZone(identifier: "UTC")!)
        for t in c.turns {
            at += 600
            try store.addTurn(turnId: t.id, userText: t.user, replyText: t.reply, replyRaw: t.reply, at: at)
            _ = try store.learnFrom(t.user, at: at, turnId: t.id)
        }
        return store
    }

    /// Her file and its side files as bytes: does any hold the string?
    static func onDisk(_ store: MemoryStore, _ needle: String) -> [String] {
        let folder = store.path.deletingLastPathComponent()
        return ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted().filter {
            (FileManager.default.contents(atPath: folder.appendingPathComponent($0).path) ?? Data()).range(of: Data(needle.utf8)) != nil
        }
    }

    static func turnIds(_ store: MemoryStore) throws -> Set<String> {
        let db = try MemoryDB(path: store.path.path)
        defer { db.close() }
        return Set(try db.query("SELECT turn_id FROM turns").compactMap { $0[0].text })
    }

    static func rows(_ store: MemoryStore) throws -> String { try store.canonicalDump() }

    // ---------------------------------------------------------------------------------------------- the adapter
    // Bound at the freeze. Each returns plain values so the counting below does not change.

    /// The key of the fact to forget: the fact whose words hold a needle (the one learned from the source turn).
    static func target(_ store: MemoryStore, _ c: Case) throws -> String? {
        try store.facts().first { f in c.needles.contains { f.text.contains($0) } }?.key
    }
    /// forgetPreview(key:): the turn ids and fact keys the confirm shows as going, and how many it says stay.
    static func preview(_ store: MemoryStore, _ key: String) throws -> (turns: Set<String>, facts: Set<String>, staying: Int) {
        guard let plan = try store.forgetPlan(key: key) else { return ([], [], 0) }
        let texts = Set(plan.facts)
        return (Set(plan.lines.map(\.id)), Set(try store.facts().filter { texts.contains($0.text) }.map(\.key)).union([key]), plan.staying.count)
    }
    /// forget(key:): returns what Undo needs (kept in RAM by the caller).
    static func forget(_ store: MemoryStore, _ key: String) throws -> Any {
        try store.forget(key: key) as Any
    }
    static func restore(_ store: MemoryStore, _ undo: Any) throws {
        if let gone = undo as? MemoryForgotten { try store.restore(gone) }
    }
    static func fix(_ store: MemoryStore, _ key: String, _ text: String) throws {
        _ = try store.fix(key: key, text: text)
    }

    // ---------------------------------------------------------------------------------------------- Forget

    @Test("Forget over the 30 stores: what goes, what stays, what the preview showed, what is left as bytes, Undo")
    func forgetOverTheSet() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable-forget-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        var noTarget = 0, saysAllGone = 0, namesLost = 0, otherFactsLost = 0, unlisted = 0, bytesClean = 0, undoExact = 0, talkLost = 0
        var lines: [String] = []
        for c in Self.cases {
            let store = try Self.build(c, home)
            defer { store.close() }
            guard let key = try Self.target(store, c) else { noTarget += 1; lines.append("s\(c.n) \(c.shape): no fact holds the value"); continue }
            let before = try Self.rows(store), turnsBefore = try Self.turnIds(store)
            let factsBefore = Dictionary(uniqueKeysWithValues: try store.facts().map { ($0.key, $0.text) })
            let shown = try Self.preview(store, key)
            let undo = try Self.forget(store, key)
            let turnsAfter = try Self.turnIds(store), factsAfter = Set(try store.facts().map(\.key))
            let goneTurns = turnsBefore.subtracting(turnsAfter), goneFacts = Set(factsBefore.keys).subtracting(factsAfter)
            let cls = Dictionary(uniqueKeysWithValues: c.turns.map { ($0.id, $0.cls) })
            let saysLeft = c.turns.filter { ($0.cls == "says" || $0.cls == "source") && turnsAfter.contains($0.id) }
            let namesGone = goneTurns.filter { cls[$0] == "names" }, talkGone = goneTurns.filter { cls[$0] == "talk" || cls[$0] == "other" }
            // another fact that went and does not hold the forgotten value (it did not copy the source turn's words)
            let othersGone = goneFacts.filter { k in k != key && !c.needles.contains { factsBefore[k]!.contains($0) } }
            let notShown = goneTurns.subtracting(shown.turns).count + goneFacts.subtracting(shown.facts).count
            let left = c.needles.flatMap { n in Self.onDisk(store, n).map { "\(n) in \($0)" } }
            if saysLeft.isEmpty { saysAllGone += 1 }
            if !namesGone.isEmpty { namesLost += 1 }
            if !talkGone.isEmpty { talkLost += 1 }
            otherFactsLost += othersGone.count
            unlisted += notShown
            if left.isEmpty { bytesClean += 1 }
            try Self.restore(store, undo)
            let back = try Self.rows(store) == before
            if back { undoExact += 1 }
            lines.append("s\(c.n) \(c.shape): says left \(saysLeft.map(\.id)); names gone \(namesGone.sorted()); talk/other turns gone "
                         + "\(talkGone.sorted()); other facts gone \(othersGone.sorted()); not shown \(notShown); bytes left \(left); undo exact \(back)")
        }
        lines.forEach { print("FORGET \($0)") }
        let n = Self.cases.count
        print("FORGET-TOTAL stores \(n); no target \(noTarget); says all gone \(saysAllGone) (bar >= 27); names-only turns lost in "
              + "\(namesLost) stores (bar <= 2); unrelated turns lost in \(talkLost) stores; other facts lost \(otherFactsLost) (bar 0); "
              + "removed but not shown \(unlisted) (bar 0); bytes clean \(bytesClean) (bar 30); undo exact \(undoExact) (bar 30)")
        #expect(n == 30)
        #expect(saysAllGone >= 27)
        #expect(namesLost <= 2)
        #expect(otherFactsLost == 0)
        #expect(unlisted == 0)
        #expect(bytesClean == n)
        #expect(undoExact == n)
    }

    // ---------------------------------------------------------------------------------------------- Fix

    @Test("Fix over 20 stores: recall gives the new value and never the old; the old is gone as bytes; said again, no duplicate")
    func fixOverTheSet() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable-fix-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        var tried = 0, newRecalled = 0, oldRecalled = 0, oldOnDisk = 0, duplicated = 0
        for c in Self.cases {
            guard let fix = c.fix else { continue }
            let store = try Self.build(c, home)
            defer { store.close() }
            guard let key = try Self.target(store, c) else { print("FIX s\(c.n): no fact holds the value"); continue }
            tried += 1
            try Self.fix(store, key, fix.line)
            let recalled = "\(try store.recall(fix.ask))"
            let hasNew = recalled.contains(fix.new), hasOld = recalled.contains(fix.old)
            let left = Self.onDisk(store, fix.old)
            let factsNow = try store.facts().count
            _ = try store.learnFrom(fix.line, at: Self.now, turnId: "again")
            let holding = try store.facts().filter { $0.text.contains(fix.new) }.count
            if hasNew { newRecalled += 1 }
            if hasOld { oldRecalled += 1 }
            if !left.isEmpty { oldOnDisk += 1 }
            let factsThen = try store.facts().count
            if holding > 1 || factsThen > factsNow { duplicated += 1 }
            print("FIX s\(c.n) \(c.shape): new recalled \(hasNew); old recalled \(hasOld); old on disk \(left); facts with the new value \(holding)")
        }
        print("FIX-TOTAL tried \(tried); new value recalled \(newRecalled); old value recalled \(oldRecalled) (bar 0); "
              + "old value on disk in \(oldOnDisk) (bar 0); duplicated after saying it again \(duplicated) (bar 0)")
        #expect(tried == 20 && newRecalled == tried && oldRecalled == 0 && oldOnDisk == 0 && duplicated == 0)
    }
}
