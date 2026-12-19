import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

/// fable-review-core round 20: Keep her memory's import against the final re-key, at phone-memory feab1aee.
/// Made-up text only. Runs in phone-memory's tree (AmikaCore/Tests/AmikaCoreTests).
///   AMIKA_R20_CAP: an old-key store at the caps (docs/reviews/tests-on-parity-guard/round17/gen_cap.py makes one).
///   AMIKA_R20_KILL + AMIKA_R20_ROLE=work|check: the kill loop (docs/reviews/tests-on-phone-memory/round20/kill.sh).
@Suite("Fable round 20: the import against the re-key", .serialized)
struct FableRound20ImportTests {
    static let phrase = "made-up passphrase 20"
    static let sealer = CryptoMemorySealer()
    static let quick: UInt32 = 1000
    static let env = ProcessInfo.processInfo.environment
    static let now = 1_800_000_000.0
    static let utc = TimeZone(identifier: "UTC")!

    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("fable-r20-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func open(_ file: URL) throws -> MemoryStore {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        return try MemoryStore(path: file, clock: { now }, zone: utc)
    }

    /// A phone that holds something: facts, a thread, a take-back record and an owed turn.
    static func phone(_ file: URL) throws -> MemoryStore {
        let store = try open(file)
        for (i, line) in ["My made-up dog Pumpernickel hates the rain.", "I work at the made-up Larkspur bakery.",
                          "My sister Odalys is moving to Tarn next Friday.", "I'm allergic to made-up zibberfruit."].enumerated() {
            try store.addTurn(turnId: "p\(i)", userText: line, replyText: "Mm.", replyRaw: "Mm.")
            _ = try store.learnFrom(line, turnId: "p\(i)")
        }
        try store.addTurn(turnId: "owed1", userText: "I start at the made-up Quillfeather shop on Monday.", replyText: "Good luck.",
                          replyRaw: "Good luck.", owed: true)
        return store
    }

    static func raw(_ file: URL, _ sql: String) throws -> [[MemoryValue]] {
        let db = try MemoryDB(path: file.path)
        defer { db.close() }
        return try db.query(sql)
    }

    static func count(_ file: URL, _ what: String) throws -> Int64 { try raw(file, "SELECT COUNT(*) FROM \(what)")[0][0].int ?? -1 }

    /// MemoryStore.canonicalDump's lines, read by another connection (no MemoryStore: nothing is re-keyed or filled).
    static func rawDump(_ file: URL) throws -> String {
        let db = try MemoryDB(path: file.path)
        defer { db.close() }
        let tables: [(String, String, String)] = [
            ("turns", "id, turn_id, at, kind, user_text, reply_text, reply_raw", "id"),
            ("facts", "id, key, kind, text, at, event_on, person, vec", "id"),
            ("fact_history", "id, key, kind, text, at, replaced_at", "id"),
            ("threads", "id, key, text, said_at, event_on, state, asked_at, settled_at", "id"),
            ("meta", "name, value", "name"),
        ]
        var lines: [String] = []
        for (table, columns, order) in tables {
            lines.append("#\(table)")
            for row in try db.query("SELECT \(columns) FROM \(table) ORDER BY \(order)") {
                lines.append(row.map(MemoryStore.cell).joined(separator: "|"))
            }
        }
        lines.append("#sqlite_sequence")
        for row in try db.query("SELECT name, seq FROM sqlite_sequence ORDER BY name") {
            lines.append(row.map(MemoryStore.cell).joined(separator: "|"))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Rows under one of the re-key's temporary keys ("\0rekey:i").
    static func temporaryKeys(_ file: URL) throws -> Int64 {
        var n: Int64 = 0
        for table in ["facts", "fact_history", "threads"] {
            n += try count(file, "\(table) WHERE hex(CAST(key AS BLOB)) LIKE '0072656B65793A%'")
        }
        return n
    }

    /// The old-key fixture's bytes (no take-back record, no owed turns), after `edit`.
    static func oldMemory(_ edit: ((MemoryDB) throws -> Void)? = nil) throws -> Data {
        let path = try MemoryStraightKeysTests.copy { db in
            try db.query("DROP TABLE IF EXISTS takeback")
            try db.query("DROP TABLE IF EXISTS owed")
            try edit?(db)
        }
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        return try Data(contentsOf: path)
    }

    struct Before {
        let dump: String, takeback: Int64, owed: Int64
        init(_ store: MemoryStore) throws {
            dump = try FableRound20ImportTests.rawDump(store.path)
            takeback = try FableRound20ImportTests.count(store.path, "takeback")
            owed = try FableRound20ImportTests.count(store.path, "owed")
        }
        func same(_ store: MemoryStore) throws -> Bool {
            try FableRound20ImportTests.rawDump(store.path) == dump && FableRound20ImportTests.count(store.path, "takeback") == takeback
                && FableRound20ImportTests.count(store.path, "owed") == owed && FableRound20ImportTests.temporaryKeys(store.path) == 0
        }
    }

    // ------------------------------------------------------------------------------------------- 1: a failure at each step

    @Test("a file that fails at each table leaves her memory, its take-back record and its owed turns as they were")
    func aFailureAtEachStepChangesNothing() throws {
        let loose = { (db: MemoryDB, table: String) in  // the table again without its constraints
            try db.query("CREATE TABLE loose_\(table) AS SELECT * FROM \(table)")
            try db.query("DROP TABLE \(table)")
            try db.query("ALTER TABLE loose_\(table) RENAME TO \(table)")
        }
        let files: [(String, (MemoryDB) throws -> Void)] = [
            ("turns: a turn with no words", { db in try loose(db, "turns"); try db.query("UPDATE turns SET user_text = NULL WHERE id = (SELECT MAX(id) FROM turns)") }),
            ("facts: two under one key", { db in try loose(db, "facts"); try db.query("UPDATE facts SET key = (SELECT key FROM facts ORDER BY id LIMIT 1) WHERE id = (SELECT MAX(id) FROM facts)") }),
            ("facts: no key column", { db in try db.query("CREATE TABLE f2 AS SELECT id, kind, text, at FROM facts"); try db.query("DROP TABLE facts"); try db.query("ALTER TABLE f2 RENAME TO facts") }),
            ("fact_history: a row with no time", { db in
                try loose(db, "fact_history")
                try db.query("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('said:x', 'said', 'A made-up line.', NULL, 1.0)") }),
            ("threads: two under one key", { db in try loose(db, "threads"); try db.query("UPDATE threads SET key = (SELECT key FROM threads ORDER BY id LIMIT 1) WHERE id = (SELECT MAX(id) FROM threads)") }),
            ("meta: a name twice", { db in
                try db.query("DROP TABLE IF EXISTS meta"); try db.query("CREATE TABLE meta (name TEXT, value TEXT)")
                try db.query("INSERT INTO meta VALUES ('life', '1'), ('life', '1')") }),
            ("meta: a flag with no value", { db in
                try db.query("DROP TABLE IF EXISTS meta"); try db.query("CREATE TABLE meta (name TEXT, value TEXT)")
                try db.query("INSERT INTO meta VALUES ('life', '1'), ('straight_keys', NULL)") }),
        ]
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.phone(home.appendingPathComponent("phone/memory.sqlite3"))
        defer { store.close() }
        let before = try Before(store)
        #expect(before.takeback > 0 && before.owed == 1)
        var refused = 0
        for (name, edit) in files {
            let memory = try Self.oldMemory(edit)
            var said = "came in"
            do { try store.importMemory(opened: memory, replacing: true) } catch { said = "\(error)"; refused += 1 }
            let same = try before.same(store)
            print("R20-1 \(name): \(said); unchanged \(same)")
            #expect(said != "came in", "\(name)")
            #expect(same, "\(name)")
        }
        print("R20-1 refused \(refused) of \(files.count)")
        // and she still works: the same store files a new line and takes it back
        try store.addTurn(turnId: "after", userText: "My made-up cousin Fennimore plays the tuba.", replyText: "Loud.", replyRaw: "Loud.")
        #expect(try store.learnFrom("My made-up cousin Fennimore plays the tuba.", turnId: "after") > 0)
        #expect(try store.takeBack(turnId: "after") > 0)
    }

    // ------------------------------------------------------------------------------------------- 2: the sealed file

    @Test("a wrong passphrase, a newer file, a cut file and a changed byte are refused whole")
    func aBadFileIsRefusedWhole() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let source = try Self.phone(home.appendingPathComponent("source/memory.sqlite3"))
        let file = try source.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        source.close()
        let store = try Self.phone(home.appendingPathComponent("phone/memory.sqlite3"))
        defer { store.close() }
        try store.addTurn(turnId: "mine", userText: "My made-up neighbour Thessaly keeps bees.", replyText: "Sweet.", replyRaw: "Sweet.")
        _ = try store.learnFrom("My made-up neighbour Thessaly keeps bees.", turnId: "mine")
        let before = try Before(store)
        var cases = 0, refused = 0, kinds: [String: Int] = [:]
        func tryFile(_ data: Data, _ what: String, phrase: String = Self.phrase, expecting: MemoryExport.Failure? = nil) throws {
            cases += 1
            do {
                try store.importMemory(data, passphrase: phrase, sealer: Self.sealer, replacing: true)
                Issue.record("came in: \(what)")
            } catch let failure as MemoryExport.Failure {
                refused += 1
                kinds["\(failure)", default: 0] += 1
                if let expecting { #expect(failure == expecting, "\(what)") }
            } catch {
                Issue.record("\(what): not a MemoryExport.Failure: \(error)")
            }
            if try !before.same(store) { Issue.record("changed: \(what)") }
        }
        try tryFile(file, "wrong passphrase", phrase: "made-up passphrase 21", expecting: .wrongPassphrase)
        try tryFile(file, "passphrase with a space after", phrase: Self.phrase + " ", expecting: .wrongPassphrase)
        try tryFile(file, "empty passphrase", phrase: "", expecting: .wrongPassphrase)
        var newer = file; newer[9] = 2
        try tryFile(newer, "format 2", expecting: .newerApp)
        var zero = file; zero[9] = 0
        try tryFile(zero, "format 0", expecting: .damaged)
        var none = file; for i in 11..<15 { none[i] = 0 }
        try tryFile(none, "0 rounds", expecting: .damaged)
        var many = file; for i in 11..<15 { many[i] = 0xff }
        try tryFile(many, "4,294,967,295 rounds", expecting: .damaged)
        try tryFile(file + Data([0]), "one byte more", expecting: .damaged)
        try tryFile(file + file, "the file twice", expecting: .damaged)
        try tryFile(Data(), "an empty file", expecting: .notAMemoryFile)
        for cut in Array(1..<90) + Array(stride(from: 90, to: file.count, by: max(1, file.count / 40))) + [file.count - 1] {
            try tryFile(file.prefix(cut), "cut at \(cut)")
        }
        let body = Array(stride(from: 59, to: file.count - 16, by: max(1, (file.count - 75) / 60)))
        for at in Array(0..<59) + body + Array((file.count - 16)..<file.count) {
            for bit: UInt8 in [1, 0x80] {
                var changed = file
                changed[at] ^= bit
                try tryFile(changed, "byte \(at) bit \(bit)")
            }
        }
        print("R20-2 refused \(refused) of \(cases) bad files, her memory unchanged after each; said: \(kinds.sorted { $0.key < $1.key })")
        #expect(refused == cases)
        // the file itself still opens afterwards
        let got = try store.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        #expect(got.facts > 0)
    }

    // ------------------------------------------------------------------------------------------- 3: what the file holds

    @Test("the export holds her rows and nothing else; the passphrase is in neither the file nor her folder")
    func whatTheExportHolds() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.phone(home.appendingPathComponent("phone/memory.sqlite3"))
        let file = try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let again = try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        #expect(file.subdata(in: 15..<43) != again.subdata(in: 15..<43))  // a fresh salt and nonce each time
        let plain = try MemoryExport.open(file, passphrase: Self.phrase, sealer: Self.sealer)
        let inner = home.appendingPathComponent("inner.sqlite3")
        try plain.write(to: inner)
        let tables = try Self.raw(inner, "SELECT name FROM sqlite_master WHERE type IN ('table', 'view', 'trigger') ORDER BY name").compactMap { $0[0].text }
        let meta = try Self.raw(inner, "SELECT name FROM meta ORDER BY name").compactMap { $0[0].text }
        print("R20-3 in the file: \(tables); meta: \(meta); \(file.count) bytes sealed, \(plain.count) plain")
        // memory-see's tables (ids and keys only) travel with the file (MemoryForgetKeepTests)
        // memory-time: what became of her promises (ids only) travels too
        #expect(Set(tables) == Set(["turns", "facts", "fact_history", "threads", "meta", "promise_marks", "sqlite_sequence"]
                                   + MemoryStore.forgetTables))
        #expect(try Self.count(inner, "turns") == 5)
        let needle = Data(Self.phrase.utf8)
        #expect(file.range(of: needle) == nil && plain.range(of: needle) == nil)
        #expect(file.range(of: Data("Pumpernickel".utf8)) == nil)  // his words are not readable in the sealed file
        #expect(plain.range(of: Data("Pumpernickel".utf8)) != nil)
        let t = Date()
        _ = Self.sealer.keys(passphrase: Data(Self.phrase.utf8), salt: Data(repeating: 7, count: 16), iterations: MemoryExport.iterations)
        print(String(format: "R20-3 the key at %d rounds: %.0f ms here (Linux, debug build, swift-crypto's HMAC; the iPhone uses CommonCrypto: not measured)",
                     MemoryExport.iterations, Date().timeIntervalSince(t) * 1000))
        store.close()
        let folder = store.path.deletingLastPathComponent()
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        print("R20-3 her folder after two exports: \(names)")
        #expect(names.allSatisfy { $0.hasPrefix("memory.sqlite3") })
        for name in names {
            let bytes = try Data(contentsOf: folder.appendingPathComponent(name))
            #expect(bytes.range(of: needle) == nil, "\(name) holds the passphrase")
        }
    }

    // ------------------------------------------------------------------------------------------- 4: an empty store's export

    @Test("an empty memory's export replaces what is here with nothing, marked, and she files again")
    func anEmptyExport() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let empty = try Self.open(home.appendingPathComponent("empty/memory.sqlite3"))
        let file = try empty.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        empty.close()
        let store = try Self.phone(home.appendingPathComponent("phone/memory.sqlite3"))
        defer { store.close() }
        let before = try Before(store)
        #expect(throws: MemoryExport.Failure.self) { try store.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer) }
        #expect(try before.same(store))
        let got = try store.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        #expect(got.turns == 0 && got.facts == 0)
        #expect(try store.threads().isEmpty && store.history().isEmpty)
        #expect(try Self.count(store.path, "takeback") == 0 && Self.count(store.path, "owed") == 0)
        #expect(try Self.count(store.path, "meta WHERE name = 'straight_keys' AND value = '2'") == 1)
        #expect(try store.recall("What do you know about Pumpernickel?").facts.isEmpty)
        try store.addTurn(turnId: "n1", userText: "My made-up dog Pumpernickel hates the rain.", replyText: "Mm.", replyRaw: "Mm.")
        #expect(try store.learnFrom("My made-up dog Pumpernickel hates the rain.", turnId: "n1") > 0)
        // an old file into an empty phone needs no OK
        let fresh = try Self.open(home.appendingPathComponent("fresh/memory.sqlite3"))
        defer { fresh.close() }
        #expect(try fresh.importMemory(opened: try Self.oldMemory()).facts == 7)
        #expect(try Self.temporaryKeys(fresh.path) == 0)
    }

    // ------------------------------------------------------------------------------------------- 5: at the caps

    @Test("an old-key file at the caps comes in as opening that store leaves it", .enabled(if: env["AMIKA_R20_CAP"] != nil))
    func atTheCaps() throws {
        let cap = URL(fileURLWithPath: Self.env["AMIKA_R20_CAP"]!)
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let copy = home.appendingPathComponent("opened/memory.sqlite3")
        try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: cap, to: copy)
        var t = Date()
        let opened = try Self.open(copy)
        let openMs = Date().timeIntervalSince(t) * 1000
        let want = try opened.canonicalDump()
        opened.close()
        let store = try Self.phone(home.appendingPathComponent("phone/memory.sqlite3"))
        defer { store.close() }
        let memory = try Data(contentsOf: cap)
        t = Date()
        let got = try store.importMemory(opened: memory, replacing: true)
        let importMs = Date().timeIntervalSince(t) * 1000
        let same = try store.canonicalDump() == want
        print(String(format: "R20-5 cap file: %d facts, %d turns, %d threads, %d history after import; import %.0f ms, open %.0f ms; same as opening: %@",
                     got.facts, got.turns, try store.threads().count, try Self.count(store.path, "fact_history"), importMs, openMs, "\(same)"))
        #expect(same)
        #expect(try Self.temporaryKeys(store.path) == 0)
        #expect(try Self.count(store.path, "takeback") == 0 && Self.count(store.path, "owed") == 0)
    }

    @Test("a fault after the re-key of the cap file takes all of it back", .enabled(if: env["AMIKA_R20_CAP"] != nil))
    func aFaultAfterTheReKeyAtTheCaps() throws {
        struct Fault: Error {}
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.phone(home.appendingPathComponent("phone/memory.sqlite3"))
        defer { store.close() }
        let before = try Before(store)
        let memory = try Data(contentsOf: URL(fileURLWithPath: Self.env["AMIKA_R20_CAP"]!))
        store.importFaultAfterRekey = Fault()
        #expect(throws: Fault.self) { try store.importMemory(opened: memory, replacing: true) }
        store.importFaultAfterRekey = nil
        #expect(try before.same(store))
        #expect(try store.facts().contains { $0.text.contains("Pumpernickel") })
        let left = try FileManager.default.contentsOfDirectory(atPath: store.path.deletingLastPathComponent().path).filter { !$0.hasPrefix("memory.sqlite3") }
        #expect(left.isEmpty)
    }

    @Test("a file over the caps: what she holds after the import, and after her next turn")
    func overTheCaps() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let bigFile = home.appendingPathComponent("big/memory.sqlite3")
        try FileManager.default.createDirectory(at: bigFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let big = try MemoryStore(path: bigFile, keepTurns: 7000, maxFacts: 3000, clock: { Self.now }, zone: Self.utc)
        for i in 0..<2500 {
            try big.learn(key: "fill:\(i)", kind: "said", text: "He fed made-up heron number \(i) at the pond.", at: Self.now - Double(3000 - i) * 60)
        }
        for i in 0..<6000 {
            try big.addTurn(turnId: "fill-\(i)", userText: "Made-up filler line \(i).", replyText: "Mm.", replyRaw: "Mm.", at: Self.now - Double(7000 - i) * 60)
        }
        let file = try big.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        big.close()
        let store = try Self.open(home.appendingPathComponent("phone/memory.sqlite3"))
        defer { store.close() }
        let got = try store.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer)
        try store.addTurn(turnId: "next", userText: "My made-up aunt Isaure collects thimbles.", replyText: "Mm.", replyRaw: "Mm.")
        _ = try store.learnFrom("My made-up aunt Isaure collects thimbles.", turnId: "next")
        let after = try store.counts()
        print("R20-5b over the caps (2,500 facts, 6,000 turns in the file; her caps 2,000 and 5,000): after import \(got.facts) facts, \(got.turns) turns; "
              + "after her next turn \(after.facts) facts, \(after.turns) turns")
        #expect(got.facts <= 2000 && got.turns <= 5000, "the import holds more than her caps: \(got)")
    }

    // ------------------------------------------------------------------------------------------- 6: killed at any moment

    static var killHome: URL { URL(fileURLWithPath: env["AMIKA_R20_KILL"] ?? "/nonexistent") }

    @Test("kill loop, the worker: imports an old-key file and her own export, one after the other, until killed",
          .enabled(if: env["AMIKA_R20_ROLE"] == "work"))
    func killWorker() throws {
        let home = Self.killHome
        let file = home.appendingPathComponent("store/memory.sqlite3")
        let a = home.appendingPathComponent("a.plain"), b = home.appendingPathComponent("b.plain")
        if !FileManager.default.fileExists(atPath: home.appendingPathComponent("ready").path) {
            let store = try Self.phone(file)
            let sealed = try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
            try MemoryExport.open(sealed, passphrase: Self.phrase, sealer: Self.sealer).write(to: a)
            if let cap = Self.env["AMIKA_R20_CAP"] { try Data(contentsOf: URL(fileURLWithPath: cap)).write(to: b) } else { try Self.oldMemory().write(to: b) }
            for (plain, name) in [(b, "b"), (a, "a"), (b, "b2"), (a, "a2")] {
                try store.importMemory(opened: try Data(contentsOf: plain), replacing: true)
                try Self.rawDump(file).write(to: home.appendingPathComponent("\(name).dump"), atomically: true, encoding: .utf8)
            }
            store.close()
            #expect(try String(contentsOf: home.appendingPathComponent("a.dump"), encoding: .utf8) == String(contentsOf: home.appendingPathComponent("a2.dump"), encoding: .utf8))
            #expect(try String(contentsOf: home.appendingPathComponent("b.dump"), encoding: .utf8) == String(contentsOf: home.appendingPathComponent("b2.dump"), encoding: .utf8))
            try Data().write(to: home.appendingPathComponent("ready"))
        }
        let store = try Self.open(file)
        let plainA = try Data(contentsOf: a), plainB = try Data(contentsOf: b)
        try "\(ProcessInfo.processInfo.processIdentifier)".write(to: home.appendingPathComponent("pid"), atomically: true, encoding: .utf8)
        var n = 0
        while true {
            try store.importMemory(opened: plainB, replacing: true)
            try store.importMemory(opened: plainA, replacing: true)
            n += 2
            try "\(n)".write(to: home.appendingPathComponent("done"), atomically: true, encoding: .utf8)
        }
    }

    @Test("kill loop, the check: her memory is one of the two whole memories, never between", .enabled(if: env["AMIKA_R20_ROLE"] == "check"))
    func killCheck() throws {
        let home = Self.killHome
        let file = home.appendingPathComponent("store/memory.sqlite3")
        let folder = file.deletingLastPathComponent()
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix("memory.sqlite3") }.sorted()
        let a = try String(contentsOf: home.appendingPathComponent("a.dump"), encoding: .utf8)
        let b = try String(contentsOf: home.appendingPathComponent("b.dump"), encoding: .utf8)
        let dump = try Self.rawDump(file)
        let state = dump == a ? "A" : dump == b ? "B" : "NEITHER"
        let temporary = try Self.temporaryKeys(file)
        let flag = try Self.count(file, "meta WHERE name = 'straight_keys' AND value = '2'")
        let store = try Self.open(file)
        let opened = try store.canonicalDump()
        store.close()
        let swept = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix("memory.sqlite3") }.sorted()
        print("R20KILL state=\(state) temporary=\(temporary) flag=\(flag) openedSame=\(opened == dump) left=\(left) afterOpen=\(swept)")
        #expect(state != "NEITHER")
        #expect(temporary == 0 && flag == 1)
        #expect(opened == dump)
        #expect(swept.isEmpty)
    }

    // ------------------------------------------------------------------------------------------- 7: what a kill leaves

    /// 20-1. importMemory(opened:) writes the unsealed memory with `.atomic`: Foundation writes ".dat.nosyncXXXX.XXXXXX"
    /// beside the target first and renames it. A kill in between leaves that file (the kill loop: 14 of 15 checks found
    /// one, a whole SQLite file of 45,056 bytes), and sweepSnapshots only knows the "amika-keep-" prefix.
    @Test("20-1: the unsealed memory a killed import left under Foundation's temporary name is swept at the next open")
    func whatAKilledAtomicWriteLeavesIsSwept() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let file = home.appendingPathComponent("phone/memory.sqlite3")
        let store = try Self.phone(file)
        store.close()
        let left = file.deletingLastPathComponent().appendingPathComponent(".dat.nosync1EF0.e18ssd")
        try Self.oldMemory().write(to: left)  // what the kill left: the imported file's memory, unsealed
        MemoryStore.sweepSnapshots(beside: file)  // the app's launch
        let again = try Self.open(file)           // and the next open
        again.close()
        let names = try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path).sorted()
        #expect(names.allSatisfy { $0.hasPrefix("memory.sqlite3") }, "still in her folder: \(names)")
    }
}
