import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

/// "Keep her memory" (MemoryExport.swift): the sealed file, and a memory exported and brought back. The memories are
/// the parity vectors' made-up stores (their `seed_sql`) and the made-up Mac file of MemoryStoreTests.
@Suite("Keep her memory: export and import")
struct MemoryExportTests {
    static let zone = MemoryStoreTests.zone
    static let phrase = "made-up passphrase 7"
    static let sealer = CryptoMemorySealer()
    static let quick: UInt32 = 1000  // the tests' own count: the file says its count, so this changes nothing else

    static func hex(_ data: Data) -> String { data.map { String(format: "%02x", $0) }.joined() }

    /// A memory opened from SQL (one of the vectors' seeds), in its own folder.
    static func store(_ home: URL, _ name: String, sql: String? = nil, now: Double = MemoryStoreTests.monday) throws -> MemoryStore {
        let file = home.appendingPathComponent("\(name)/memory.sqlite3")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let sql {
            let db = try MemoryDB(path: file.path)
            try db.script(sql)
            db.close()
        }
        return try MemoryStore(path: file, clock: { now }, zone: zone)
    }

    /// They say `text` (filed as her brain files it) and she answers `reply`.
    static func say(_ store: MemoryStore, _ id: String, _ text: String, _ reply: String) throws {
        try store.addTurn(turnId: id, userText: text, replyText: reply, replyRaw: reply)
        _ = try store.learnFrom(text, turnId: id)
    }

    /// Every distinct seed in the vectors: memories the brain's tests and the evals made (made up), small and large.
    static func seeds() throws -> [String] {
        var seen = Set<String>(), out: [String] = []
        for name in ["brain", "evals"] {
            for scenario in try MemoryParityTests.load(name).scenarios {
                for op in scenario.ops { if let sql = op.seed_sql, seen.insert(sql).inserted { out.append(sql) } }
            }
        }
        return out
    }

    @Test("the file is its header, then the sealed memory: the same bytes for the same salt and nonce")
    func layout() throws {
        let memory = Data("SQLite format 3\u{0} made-up rows".utf8)
        let salt = Data(repeating: 7, count: 16), nonce = Data(repeating: 9, count: 12)
        let file = try MemoryExport.seal(memory, passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick, salt: salt, nonce: nonce)
        #expect(file.count == MemoryExport.headerSize + memory.count + MemoryExport.tagSize)
        #expect(file.prefix(8) == Data("AMIKAMEM".utf8))
        #expect([UInt8](file[8..<15]) == [0, 1, 1, 0, 0, 0x03, 0xe8])  // format 1, PBKDF2, 1000 rounds
        #expect(file[15..<31] == salt && file[31..<43] == nonce)
        #expect(try MemoryExport.seal(memory, passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick, salt: salt, nonce: nonce) == file)
        #expect(try MemoryExport.open(file, passphrase: Self.phrase, sealer: Self.sealer) == memory)
        // fresh salt and nonce each time otherwise: two exports of one memory never share bytes after the header's start
        let a = try MemoryExport.seal(memory, passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let b = try MemoryExport.seal(memory, passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        #expect(a[15..<43] != b[15..<43] && a.suffix(from: 59) != b.suffix(from: 59))
        // a passphrase written with a combining accent opens a file sealed with the composed one
        let accented = try MemoryExport.seal(memory, passphrase: "caf\u{e9} au lait", sealer: Self.sealer, iterations: Self.quick)
        #expect(try MemoryExport.open(accented, passphrase: "cafe\u{301} au lait", sealer: Self.sealer) == memory)
    }

    @Test("every made-up memory in the vectors comes back row for row")
    func roundTrip() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let seeds = try Self.seeds()
        #expect(seeds.count >= 2)
        for (i, sql) in seeds.enumerated() {
            let from = try Self.store(home, "from\(i)", sql: sql)
            let file = try from.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
            let to = try Self.store(home, "to\(i)")  // a fresh install
            try to.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer)
            #expect(try to.canonicalDump() == from.canonicalDump(), "seed \(i)")
            from.close()
            to.close()
        }
    }

    @Test("the file holds her memory's tables and not the crisis screen's take-back bookkeeping")
    func whatIsIn() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.store(home, "m")
        try Self.say(store, "t1", "My made-up dog Pip loves the beach.", "Pip sounds fun.")
        let memory = try MemoryExport.open(try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick), passphrase: Self.phrase, sealer: Self.sealer)
        let file = home.appendingPathComponent("look.sqlite3")
        try memory.write(to: file)
        let db = try MemoryDB(path: file.path)
        let tables = Set(try db.query("SELECT name FROM sqlite_master WHERE type = 'table'").compactMap { $0[0].text })
        #expect(tables == Set(MemoryStore.tables + MemoryStore.forgetTables + ["sqlite_sequence"]))  // memory-see's travel too
        #expect(try db.query("SELECT COUNT(*) FROM turns")[0][0].int == 1)
        db.close()
        store.close()
    }

    @Test("a wrong passphrase, or a cut or changed file, changes nothing and says which it was")
    func failures() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let from = try Self.store(home, "from")
        try Self.say(from, "t1", "My made-up sister Ilse lives in Varn.", "Varn!")
        let file = try from.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let to = try Self.store(home, "to")
        let empty = try to.canonicalDump()
        func fails(_ data: Data, _ phrase: String = Self.phrase) -> MemoryExport.Failure? {
            do { try to.importMemory(data, passphrase: phrase, sealer: Self.sealer); return nil } catch { return error as? MemoryExport.Failure }
        }
        #expect(fails(file, "made-up passphrase 8") == .wrongPassphrase)
        for cut in [0, 5, 8, 20, 58, 59, 74, 75, file.count / 2, file.count - 1] {
            #expect(fails(file.prefix(cut)) == (cut < 8 ? .notAMemoryFile : .damaged), "cut at \(cut)")
        }
        for at in [59, file.count / 2, file.count - 1] {  // the memory, and its tag
            var changed = file
            changed[at] ^= 0x01
            #expect(fails(changed) == .damaged, "byte \(at)")
        }
        var renamed = file
        renamed[0] = UInt8(ascii: "X")
        #expect(fails(renamed) == .notAMemoryFile)
        #expect(fails(Data("SQLite format 3\u{0}".utf8)) == .notAMemoryFile)  // a bare memory file is not one of these
        #expect(fails(try MemoryExport.seal(Data("not a memory".utf8), passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)) == .damaged)
        #expect(try to.canonicalDump() == empty)
        // a picked file is looked at before it is read whole: its size, then its first bytes
        #expect(MemoryExport.precheck(size: file.count, head: file.prefix(8)) == nil)
        #expect(MemoryExport.precheck(size: MemoryExport.largestFile + 1, head: file.prefix(8)) == .tooLarge)
        #expect(MemoryExport.precheck(size: file.count, head: Data("SQLite f".utf8)) == .notAMemoryFile)
        #expect(MemoryExport.precheck(size: 40, head: file.prefix(8)) == .notAMemoryFile)
        // a file that asks for more rounds than any Amika writes is refused before any work (review round 15)
        var rounds = file
        rounds.replaceSubrange(11..<15, with: [0x00, 0x1E, 0x84, 0x81])  // 2,000,001
        #expect(fails(rounds) == .damaged)
        #expect(throws: MemoryExport.Failure.shortPassphrase) { try from.exportMemory(passphrase: "short", sealer: Self.sealer) }
        from.close()
        to.close()
    }

    @Test("a sealed file whose memory is damaged inside changes nothing, and no unsealed copy is left behind")
    func untrusted() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let from = try Self.store(home, "from")
        try Self.say(from, "t1", "My made-up sister Ilse lives in Varn.", "Varn!")
        let file = try from.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        var plain = try MemoryExport.open(file, passphrase: Self.phrase, sealer: Self.sealer)
        let pageSize = Int(plain[16]) << 8 | Int(plain[17])
        #expect(plain.count > pageSize * 2)
        for at in pageSize..<(pageSize + 12) { plain[at] = 0xFF }  // page 2's b-tree header: not a page SQLite reads
        let damaged = try MemoryExport.seal(plain, passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let to = try Self.store(home, "to")
        try Self.say(to, "u1", "My made-up cat Mott sleeps all day.", "Mott!")
        let before = try to.canonicalDump()
        #expect(throws: MemoryExport.Failure.damaged) {
            try to.importMemory(damaged, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        }
        #expect(try to.canonicalDump() == before)
        // nothing unsealed stays beside either memory, after an export, a failed import and a good one
        try to.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        for name in ["from", "to"] {
            let left = try FileManager.default.contentsOfDirectory(atPath: home.appendingPathComponent(name).path)
            #expect(!left.contains { $0.hasPrefix(MemoryStore.snapshotPrefix) }, "\(name): \(left)")
        }
        from.close()
        to.close()
    }

    @Test("what a killed export or import left beside her memory is gone at the next open")
    func sweep() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let first = try Self.store(home, "mine")
        first.close()
        let folder = home.appendingPathComponent("mine")
        let left = folder.appendingPathComponent("\(MemoryStore.snapshotPrefix)import-made-up.sqlite3")
        try Data("made-up unsealed memory".utf8).write(to: left)
        try Data("other".utf8).write(to: folder.appendingPathComponent("not-ours.txt"))
        try Data("[]".utf8).write(to: folder.appendingPathComponent(LearnQueueFile.fileName))
        // a database under a name nobody chose here (a temporary file's, killed before its rename: round 20-1), with
        // its side file, and a hidden one: swept whatever they are called
        let sqlite = Data("SQLite format 3\u{0}".utf8) + Data("made-up unsealed memory".utf8)
        let named = ["made-up-temporary-name", ".hidden made-up name", "made-up.sqlite3"]
        for name in named { try sqlite.write(to: folder.appendingPathComponent(name)) }
        try Data("made-up wal".utf8).write(to: folder.appendingPathComponent("made-up.sqlite3-wal"))
        let again = try Self.store(home, "mine")
        #expect(!FileManager.default.fileExists(atPath: left.path))
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("not-ours.txt").path))
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(LearnQueueFile.fileName).path))
        let now = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        for name in named + ["made-up.sqlite3-wal"] { #expect(!now.contains(name), "\(name) still there: \(now)") }
        #expect(try now.contains("memory.sqlite3") && again.counts().turns == 0)  // hers stays, and opens
        again.close()
    }

    @Test("a file over her caps comes in trimmed to them, as her next turn and fact would trim it (round 20-2)")
    func caps() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let from = try Self.store(home, "from")
        for i in 0..<12 {
            try from.learn(key: "made-up:\(i)", kind: "said", text: "Made-up heron \(i) at the pond.", at: MemoryStoreTests.monday - Double(100 - i))
            try from.addTurn(turnId: "t\(i)", userText: "Made-up line \(i).", replyText: "Mm.", replyRaw: "Mm.", at: MemoryStoreTests.monday - Double(100 - i))
        }
        try from.learn(key: "made-up:core", kind: "core", text: "Made-up core line.", at: MemoryStoreTests.monday - 500)
        let file = try from.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let path = home.appendingPathComponent("small/memory.sqlite3")
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        let to = try MemoryStore(path: path, keepTurns: 5, maxFacts: 4, clock: { MemoryStoreTests.monday }, zone: Self.zone)
        let got = try to.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer)
        #expect(got.turns == 5 && got.facts == 4, "\(got)")
        let kept = try to.facts().map(\.key).sorted()
        #expect(kept == ["made-up:10", "made-up:11", "made-up:9", "made-up:core"], "the oldest he said went first; core stays: \(kept)")
        from.close()
        to.close()
    }

    @Test("what was forgotten here stays forgotten through an older file; a fact with no recorded source comes back; the screen says so")
    func forgottenHereStaysForgotten() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.store(home, "mine")
        defer { store.close() }
        try Self.say(store, "t1", "My made-up sister Quillon moves to Brask on Friday.", "Big week.")
        try Self.say(store, "t2", "I am allergic to made-up tarnberries.", "Noted.")
        #expect(try store.threads().contains { $0.text.contains("Quillon") })
        // the tarnberry fact as one kept before an update recorded sources
        let old = try #require(try store.facts().first { $0.text.contains("tarnberries") })
        try store.write("DELETE FROM fact_source WHERE key = ?", [.text(old.key)])
        let file = try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        #expect(try store.forgetThread())  // "Forget that", after the export: its source is recorded
        #expect(try !store.threads().contains { $0.text.contains("Quillon") })
        _ = try #require(try store.forget(key: old.key))
        #expect(try !store.facts().contains { $0.text.contains("tarnberries") })
        try store.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        #expect(try !store.threads().contains { $0.text.contains("Quillon") }, "forgotten here, with a source: stays gone")
        #expect(try !store.facts().contains { $0.text.contains("Quillon") })
        #expect(try store.facts().contains { $0.text.contains("tarnberries") }, "no recorded source: the file brings it back")
        let line = KeepMemoryWords.olderFile.lowercased()
        #expect(line.contains("forget") && line.contains("exported") && line.contains("stays forgotten")
                && line.contains("before an update") && !line.contains("everything"))
    }

    @Test("a memory that already holds something is replaced only with his OK, and then all of it")
    func notEmpty() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let from = try Self.store(home, "from")
        try Self.say(from, "t1", "My name is Tavi.", "Hi Tavi.")
        let file = try from.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let to = try Self.store(home, "to")
        try Self.say(to, "u1", "My made-up cat Mott sleeps all day.", "Mott!")
        try Self.say(to, "u2", "I work at a made-up bakery called Crumb.", "Nice.")
        let before = try to.canonicalDump()
        let held = try to.counts()
        #expect(throws: MemoryExport.Failure.notEmpty(facts: held.facts, turns: held.turns)) {
            try to.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer)
        }
        #expect(try to.canonicalDump() == before)
        try to.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        #expect(try to.canonicalDump() == from.canonicalDump())
        #expect(try !to.recall("What's my cat called?").block().contains("Mott"))
        from.close()
        to.close()
    }

    @Test("a file from a newer app is refused with words; an older memory is brought up to date")
    func versions() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let to = try Self.store(home, "to", now: MemoryStoreTests.monday + 86400)
        var newer = try MemoryExport.seal(Data("SQLite format 3\u{0}".utf8), passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        newer[9] = 2  // format 2
        #expect(throws: MemoryExport.Failure.newerApp) { try to.importMemory(newer, passphrase: "any passphrase at all", sealer: Self.sealer) }
        #expect(MemoryExport.Failure.newerApp.description == "This file is from a newer Amika. Update the app, then import it.")
        // the Mac's old schema (no threads, no meta, facts without their newer columns), sealed as an older app would have
        let old = home.appendingPathComponent("old.sqlite3")
        try MemoryStoreTests.oldMacFile(old)
        let file = try MemoryExport.seal(try Data(contentsOf: old), passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let got = try to.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer)
        #expect(got.turns == 6 && got.facts > 1)
        #expect(try to.recall("How's Pip doing?").block().contains("Pip"))
        to.close()
    }
}

@Suite("Keep her memory: the screens' words")
struct KeepMemoryWordsTests {
    @Test("the export footer waits for him to type; each failure says what happened, and unlock only when it was shut")
    func words() {
        #expect(KeepMemoryWords.exportFooter(passphrase: "", again: "") == KeepMemoryWords.passphraseNote)
        #expect(KeepMemoryWords.exportFooter(passphrase: "short", again: "") == MemoryExport.Failure.shortPassphrase.description)
        #expect(KeepMemoryWords.exportFooter(passphrase: "made-up phrase", again: "made-up phrase") == KeepMemoryWords.passphraseNote)
        #expect(KeepMemoryWords.failed(KeepMemoryWords.MemoryShut()).contains("Unlock"))
        #expect(!KeepMemoryWords.failed(MemoryDBError(description: "made-up failure")).contains("Unlock"))
        #expect(KeepMemoryWords.failed(MemoryDBError(description: "database or disk is full")).contains("space"))
        #expect(KeepMemoryWords.failed(MemoryExport.Failure.damaged) == MemoryExport.Failure.damaged.description)
        #expect(MemoryStore.notHerMemory("NOT NULL constraint failed: facts.key") && !MemoryStore.notHerMemory("disk I/O error"))
    }

    @Test("a turn that waited through an import is asked again, never told it was deleted; each wait has its words")
    func importWords() {
        let line = KeepMemoryWords.turnDuringImport.lowercased()
        #expect(!line.contains("delet") && line.contains("again"))
        for words in [KeepMemoryWords.sealing, KeepMemoryWords.opening, KeepMemoryWords.replacing, KeepMemoryWords.deleteAllRunning] {
            #expect(!words.isEmpty)
        }
        #expect(!KeepMemoryWords.replacing.lowercased().contains("delet"))
    }

    @Test("Setup's row shows only while her memory is empty, and goes once she knows anything")
    func setupRow() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try MemoryExportTests.store(home, "fresh")
        var held = try store.counts()
        #expect(KeepMemoryWords.showsInSetup(turns: held.turns, facts: held.facts))
        try MemoryExportTests.say(store, "t1", "My name is Tavi.", "Hi Tavi.")
        held = try store.counts()
        #expect(!KeepMemoryWords.showsInSetup(turns: held.turns, facts: held.facts))
        #expect(!KeepMemoryWords.showsInSetup(turns: 0, facts: 1) && !KeepMemoryWords.showsInSetup(turns: 1, facts: 0))
    }

    @Test("the Export button waits for a long enough passphrase, typed the same twice")
    func passphrase() {
        #expect(KeepMemoryWords.problem(passphrase: "short", again: "short") == MemoryExport.Failure.shortPassphrase.description)
        #expect(KeepMemoryWords.problem(passphrase: "made-up phrase", again: "made-up phrse") == "The two passphrases are not the same.")
        #expect(KeepMemoryWords.problem(passphrase: "made-up phrase", again: "made-up phrase") == nil)
    }

    @Test("what he is told: counts, the replace question, failures, and that the file is his")
    func lines() {
        // a turn is counted as what it is, one exchange, never a "conversation" (fable-review-core round 20)
        #expect(KeepMemoryWords.imported(turns: 1, facts: 1)
                == "She remembers again: 1 thing about you, 1 exchange with you (one is a thing said and its reply).")
        #expect(KeepMemoryWords.imported(turns: 310, facts: 42)
                == "She remembers again: 42 things about you, 310 exchanges with you (one is a thing said and its reply).")
        #expect(KeepMemoryWords.replaceMessage(facts: 42, turns: 310).hasPrefix(
            "She already knows 42 things about you and holds 310 exchanges with you (one is a thing said and its reply) here."))
        for line in [KeepMemoryWords.imported(turns: 310, facts: 42), KeepMemoryWords.replaceMessage(facts: 42, turns: 310)] {
            #expect(!line.contains("conversation"))
        }
        // after the import's commit her memory was replaced: never "nothing was changed"
        let after = KeepMemoryWords.failed(MemoryStore.ReplacedThenFailed(error: MemoryDBError(description: "made-up failure")))
        #expect(after == KeepMemoryWords.replacedThenFailed && after.contains("replaced") && !after.lowercased().contains("nothing was changed"))
        #expect(KeepMemoryWords.replaceMessage(facts: 42, turns: 310).contains("export her memory first"))
        #expect(KeepMemoryWords.failed(MemoryExport.Failure.wrongPassphrase) == "That passphrase doesn't open this file. Nothing was changed.")
        #expect(KeepMemoryWords.failed(CocoaError(.fileReadNoPermission)) == "That didn't work, and nothing was changed. Try again.")
        #expect(DeleteAll.exportedFiles.contains("yours") && KeepMemoryWords.exported().contains("yours"))
        // no word of the file names anything of theirs: the default name is the same for everyone
        #expect(KeepMemoryWords.fileName == "Amika memory" && KeepMemoryWords.fileExtension == "amikamemory")
    }
}
