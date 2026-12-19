import Foundation
import Testing
@testable import AmikaCore
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// Her memory on the iPhone (MemoryStore): what parity with memory.py does not cover by itself. Delete All leaves
/// nothing behind, a wipe that cannot remove its file still leaves a memory that works, the Mac's file imports, the
/// learn call's prompt and parser match ollama.py, and recall and filing are fast enough with a full memory. All text
/// here is made up.
@Suite("Her memory on the iPhone: Delete All, import, learn call, speed")
struct MemoryStoreTests {
    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("amika-memory-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static let zone = TimeZone(identifier: "America/New_York")!
    static let monday = 1794805200.0  // Mon 2026-11-16 00:00 in New York

    // MARK: SHA-256 (her fact keys)

    @Test("SHA-256 matches the FIPS 180-4 examples")
    func sha256() {
        #expect(MemorySHA256.hex(Array("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        #expect(MemorySHA256.hex([UInt8]()) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(MemorySHA256.hex(Array("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8))
                == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
        #expect(MemorySHA256.hex(Array(repeating: UInt8(ascii: "a"), count: 1_000_000))
                == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")
    }

    // MARK: the learn call

    struct LearnVectors: Decodable {
        struct Prompt: Decodable { let user: String; let reply: String; let now: Double; let tz: String; let prompt: String
                                   let num_predict: Int; let json: Bool }
        struct Parse: Decodable { let raw: String; let said: String; let facts: [String] }
        struct Empty: Decodable { struct Case: Decodable { let fact: String; let empty: Bool }
                                  let phrases: [String]; let cases: [Case] }
        let learn_tokens: Int
        let prompts: [Prompt]
        let parses: [Parse]
        let learn_empty: Empty
        struct His: Decodable { let fact: String; let said: String; let his: String? }
        let about_him: [His]
    }

    @Test("the learn call's prompt and parser are ollama.py's, character for character")
    func learnCall() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/memory/learn", withExtension: "json"))
        let v = try JSONDecoder().decode(LearnVectors.self, from: Data(contentsOf: url))
        #expect(v.learn_tokens == MemoryLearnCall.maxTokens)
        #expect(v.prompts.count >= 4 && v.parses.count >= 12)
        for p in v.prompts {
            let zone = try #require(TimeZone(identifier: p.tz))
            let mine = MemoryLearnCall.prompt(userText: p.user, replyText: p.reply, now: Date(timeIntervalSince1970: p.now), zone: zone)
            #expect(Array(mine.utf8) == Array(p.prompt.utf8), "prompt for \(p.user.prefix(40))")
            #expect(p.num_predict == MemoryLearnCall.maxTokens && p.json && MemoryLearnCall.format == "json")
        }
        for p in v.parses {
            // ollama.py `facts`: the parse, then each fact through about_him with his words (as BrainLearn and phone-turn)
            #expect(MemoryLearnCall.his(MemoryLearnCall.parse(p.raw), said: p.said) == p.facts, "parse of \(p.raw.prefix(60))")
        }
        // ollama.py LEARN_EMPTY and learn_empty: the same phrases, and the same verdict on every made-up fact
        #expect(v.learn_empty.phrases == MemoryLearnCall.emptyPhrases)
        #expect(v.learn_empty.cases.count >= 12 && v.learn_empty.cases.contains { $0.empty } && v.learn_empty.cases.contains { !$0.empty })
        for c in v.learn_empty.cases {
            #expect(MemoryLearnCall.empty(c.fact) == c.empty, "empty(\(c.fact))")
        }
        // about_him.py: the same fact, or the same drop, for every recorded case (F-phone-35/37)
        #expect(v.about_him.count >= 90 && v.about_him.contains { $0.his == nil } && v.about_him.contains { $0.his != $0.fact && $0.his != nil })
        for c in v.about_him {
            #expect(MemoryLearnCall.aboutHim(c.fact, said: c.said) == c.his, "aboutHim(\(c.fact)) on \(c.said.prefix(50))")
        }
        #expect(MemoryLearnCall.his(["He went to college.", "His name is Jake.", "He plays guitar in a covers band."],
                                    said: "My friend Jake from college plays guitar in a covers band.")
                == ["He went to college.", "His friend is named Jake.", "His friend Jake plays guitar in a covers band."])
        // run 47579050144 kept "His name is not provided." on swift: it is no fact about him
        #expect(MemoryLearnCall.empty("His name is not provided.") && MemoryLearnCall.empty("NOT PROVIDED")
                && !MemoryLearnCall.empty("He provided the snacks."))
    }

    // MARK: Delete All

    static func filled(_ folder: URL, clock: @escaping () -> Double = { monday + 9 * 3600 }) throws -> MemoryStore {
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: clock, zone: zone)
        try store.addTurn(turnId: "t1", userText: "My name is Tavi. My sister Wren is moving to Galway on Friday.",
                          replyText: "Tavi! Big week.", replyRaw: "[casual_happy]\"Tavi! Big week.\"")
        #expect(try store.learnFrom("My name is Tavi. My sister Wren is moving to Galway on Friday.") > 0)
        try store.addTurn(turnId: "t2", userText: "Actually it's Saturday, not Friday.", replyText: "Saturday, then.",
                          replyRaw: "[casual_neutral]\"Saturday, then.\"")
        _ = try store.learnFrom("Actually it's Saturday, not Friday.")
        _ = try store.learnInferred([.string("He likes cold-brew coffee.")], said: "I live on cold brew.")
        return store
    }

    @Test("Delete All leaves no row and no file behind, and the next turn starts an empty memory")
    func deleteAll() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.filled(home)
        #expect(try store.counts().turns == 2)
        #expect(try store.counts().facts > 0)
        #expect(!(try store.threads()).isEmpty)
        _ = try store.recall("Where is my sister moving?")  // so she holds his words in memory too
        #expect(store.textsHeld > 0)
        let gone = try store.deleteAll()
        #expect(store.textsHeld == 0)  // and not in memory either
        #expect(gone.turns == 2 && gone.facts > 0)
        let left = try FileManager.default.contentsOfDirectory(atPath: home.path)
        #expect(left.isEmpty, "files left after Delete All: \(left)")
        for file in store.files { #expect(!FileManager.default.fileExists(atPath: file.path)) }
        // the next call makes a new, empty memory: no row of before comes back
        #expect(try store.counts() == (0, 0))
        #expect(try store.facts().isEmpty && store.history().isEmpty && store.threads().isEmpty && store.recentTurns(50).isEmpty)
        let dump = try store.canonicalDump()
        #expect(!dump.contains(String("Wren".utf8.map { String(format: "%02x", $0) }.joined())))
        #expect(try store.recall("Where is my sister moving?").block() == "")
        store.close()
        // and nothing of hers is in the bytes on disk either
        for file in store.files where FileManager.default.fileExists(atPath: file.path) {
            let bytes = try Data(contentsOf: file)
            #expect(bytes.range(of: Data("Wren".utf8)) == nil && bytes.range(of: Data("Tavi".utf8)) == nil)
        }
    }

    @Test("a wipe that cannot remove the file still leaves her a memory that works (memory.py's test)")
    func wipeThatFails() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try MemoryStore(path: home.appendingPathComponent("memory.sqlite3"), zone: Self.zone)
        try store.addTurn(turnId: "t1", userText: "My name is Tavi.", replyText: "Hi Tavi.", replyRaw: "[casual_happy]\"Hi Tavi.\"")
        struct Locked: Error {}
        store.removeItem = { _ in throw Locked() }
        #expect(throws: Locked.self) { try store.wipe() }
        store.removeItem = { try FileManager.default.removeItem(at: $0) }
        #expect(try store.counts().turns == 1)  // nothing was deleted, and nothing is broken
        try store.addTurn(turnId: "t2", userText: "Still there?", replyText: "Yes.", replyRaw: "[casual_smile]\"Yes.\"")
        #expect(try store.wipe().turns == 2)
        #expect(try store.counts() == (0, 0))
        store.close()
    }

    // MARK: file protection

    @Test("her files are readable on a locked phone once he has unlocked it: completeUntilFirstUserAuthentication")
    func fileProtection() throws {
        // The source: the class, set on the folder and every file each time her memory is opened
        let source = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Sources/AmikaCore/MemoryStore.swift").standardizedFileURL, encoding: .utf8)
        #expect(source.contains("fileProtection = FileProtectionType.completeUntilFirstUserAuthentication"))
        #expect(source.contains("        do { try protecting(folder, files); pendingProtection = false } catch { pendingProtection = true }\n        try db.script(MemoryStore.changeLog)"))
        #expect(source.contains("DispatchQueue.global(qos: .utility).async { store.retryProtection(force: true) }"))
        #expect(source.contains("protecting: MemoryStore.setProtection)"))
        #expect(source.contains("setAttributes([.protectionKey: MemoryStore.fileProtection], ofItemAtPath: folder.path)"))
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.filled(home)
        defer { store.close() }
        #if os(iOS) || os(watchOS)
        // On the device: the attribute itself, on the file and its -wal and -shm
        for file in store.files.prefix(3) {
            let got = try FileManager.default.attributesOfItem(atPath: file.path)[.protectionKey] as? FileProtectionType
            #if targetEnvironment(simulator)
            if got == nil { print("MEMORY-PROTECTION \(file.lastPathComponent): the simulator keeps no class (not measured)"); continue }
            #endif
            #expect(got == MemoryStore.fileProtection, "\(file.lastPathComponent): \(String(describing: got))")
        }
        #else
        #expect(try store.counts().turns == 2)  // no data protection classes here (macOS, Linux): the source check stands
        #endif
    }

    @Test("a protection class iOS refuses does not keep her memory shut: she opens, retries once a minute, and at the next unlock")
    func protectionThatThrows() async throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        struct Refused: Error {}
        final class Phone: @unchecked Sendable {
            let lock = NSLock(); var locked = true; var tries = 0
            func tried() -> Int { lock.lock(); defer { lock.unlock() }; return tries }
        }
        let phone = Phone()
        let center = NotificationCenter()  // its own: a test beside it posts the same unlock
        let store = try MemoryStore(path: home.appendingPathComponent("memory.sqlite3"), zone: Self.zone, notifications: center) { _, _ in
            phone.lock.lock(); defer { phone.lock.unlock() }
            phone.tries += 1
            if phone.locked { throw Refused() }
        }
        defer { store.close() }
        var now = 1e12  // far past open's try on the real clock
        store.uptime = { now }
        #expect(store.protectionPending && phone.tried() == 1)
        try store.addTurn(turnId: "t1", userText: "My sister Wren moved to Oslo.", replyText: "Oh, nice.", replyRaw: "Oh, nice.")
        #expect(try store.learnFrom("My sister Wren moved to Oslo.") > 0)
        #expect(try store.recall("Where did my sister move?").block().contains("Oslo"))  // her memory works meanwhile
        #expect(phone.tried() == 2)  // the first call, long after open's try, tried again...
        _ = try store.counts()
        #expect(phone.tried() == 2)  // ...and within the minute, no call asks again
        now += MemoryStore.protectionRetrySeconds
        _ = try store.counts()
        #expect(store.protectionPending && phone.tried() == 3)  // a minute on: once more
        phone.lock.withLock { phone.locked = false }
        center.post(name: MemoryStore.protectedDataAvailable, object: nil)  // he unlocked
        // The retry runs on a global queue (MemoryStore's observer). Task.sleep, not Thread.sleep: a sleeping test
        // holds a pool thread (OffPool.swift).
        let waited = Date()
        while store.protectionPending && Date().timeIntervalSince(waited) < 600 { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(!store.protectionPending && phone.tried() == 4)  // set at the unlock, off the posting thread
        now += 10 * MemoryStore.protectionRetrySeconds
        _ = try store.counts()
        #expect(phone.tried() == 4)  // set: not tried again
    }

    @Test("the unlock's retry runs off the thread that posted it, which never waits for the store's lock")
    func unlockRetryIsOffThePostingThread() async throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        struct Refused: Error {}
        final class Seen: @unchecked Sendable { let lock = NSLock(); var threads: [Bool] = [] }
        let seen = Seen()
        let center = NotificationCenter()  // its own: a test beside it posts the same unlock
        let store = try MemoryStore(path: home.appendingPathComponent("memory.sqlite3"), zone: Self.zone, notifications: center) { _, _ in
            seen.lock.lock(); seen.threads.append(Thread.isMainThread); let first = seen.threads.count == 1; seen.lock.unlock()
            if first { throw Refused() }
        }
        defer { store.close() }
        final class Ran: @unchecked Sendable { var on: Thread? }
        let ran = Ran()
        store.uptime = { ran.on = ran.on ?? Thread.current; return 0 }
        ran.on = nil
        // The post and the wait run on a thread of their own (OffPool.swift): a sleeping test holds a pool thread.
        let saw = try await OffPool.run { () -> (pending: Bool, offThePostingThread: Bool) in
            let posted = Thread.current
            center.post(name: MemoryStore.protectedDataAvailable, object: nil)
            let waited = Date()
            while store.protectionPending && Date().timeIntervalSince(waited) < 600 { Thread.sleep(forTimeInterval: 0.01) }
            return (store.protectionPending, ran.on != nil && ran.on !== posted)
        }
        #expect(!saw.pending)
        #expect(saw.offThePostingThread)
    }

    @Test("Delete All leaves none of his words in the stem caches; a store closed and a memory warning drop them too")
    func stemCachesForgetHisWords() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try MemoryStore(path: home.appendingPathComponent("memory.sqlite3"), zone: Self.zone)
        let said = "My cousin Zorvelle plays the quintabone on Thursdays."
        try store.addTurn(turnId: "t1", userText: said, replyText: "Fun.", replyRaw: "Fun.")
        try store.learnFrom(said)
        _ = try store.recall("What does Zorvelle play?")
        _ = MemoryRules.stems(said)
        try store.deleteAll()
        #expect(!MemoryRules.cacheHolds("zorvelle") && !MemoryRules.cacheHolds("quintabone"))
        #expect(store.textsHeld == 0)
        // closed (PhoneHerMind.wipe closes the store, then removes the folder)
        let again = try MemoryStore(path: home.appendingPathComponent("memory.sqlite3"), zone: Self.zone)
        try again.learnFrom("My landlord Brixley fixed the quintabone shelf.")
        _ = MemoryRules.stems("My landlord Brixley fixed the quintabone shelf.")
        again.close()
        #expect(!MemoryRules.cacheHolds("brixley"))
        // the system's memory warning
        _ = MemoryRules.stems("Ondrava sings in the choir.")
        NotificationCenter.default.post(name: MemoryRules.memoryWarning, object: nil)
        #expect(!MemoryRules.cacheHolds("ondrava"))
    }

    // MARK: the Mac's file

    /// A Mac memory from before facts had a day, a person or a meaning, and before her life memory: turns only.
    static func oldMacFile(_ url: URL) throws {
        let db = try MemoryDB(path: url.path)
        try db.script("""
            CREATE TABLE turns (id INTEGER PRIMARY KEY AUTOINCREMENT, turn_id TEXT NOT NULL, at REAL NOT NULL,
                kind TEXT NOT NULL DEFAULT 'talk', user_text TEXT NOT NULL, reply_text TEXT NOT NULL, reply_raw TEXT NOT NULL);
            CREATE TABLE facts (id INTEGER PRIMARY KEY AUTOINCREMENT, key TEXT NOT NULL UNIQUE, kind TEXT NOT NULL,
                text TEXT NOT NULL, at REAL NOT NULL);
            """)
        let said = ["My name is Tavi.", "My dog Pip hates the rain.", "I work at a bike shop called Spoke.",
                    "I'm allergic to shellfish.", "My brother Ollie lives in Cork.", "Hm, okay."]
        for (i, text) in said.enumerated() {
            try db.query("INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES (?, ?, 'talk', ?, 'Mm.', '[casual_neutral]\"Mm.\"')",
                         [.text("mac-\(i)"), .real(monday + Double(i) * 600), .text(text)])
        }
        try db.query("INSERT INTO facts (key, kind, text, at) VALUES ('name', 'core', 'His name is Tavi.', ?)", [.real(monday)])
        db.close()
    }

    @Test("the Mac's memory imports once, into an empty memory, as the Mac's brain would open it")
    func importMac() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let mac = home.appendingPathComponent("mac/memory.sqlite3")
        try FileManager.default.createDirectory(at: mac.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.oldMacFile(mac)
        let copy = home.appendingPathComponent("copy/memory.sqlite3")
        try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: mac, to: copy)
        let clock = { Self.monday + 86400 }
        let opened = try MemoryStore(path: copy, clock: clock, zone: Self.zone)  // what memory.py does on opening it
        let phone = try MemoryStore(path: home.appendingPathComponent("phone/memory.sqlite3"), clock: clock, zone: Self.zone)
        let got = try phone.importMacStore(from: mac)
        #expect(got.turns == 6 && got.facts > 1)
        #expect(try phone.canonicalDump() == opened.canonicalDump())
        #expect(try phone.recall("How's Pip doing?").block().contains("Pip"))
        // never over a memory that has something in it
        #expect(throws: (any Error).self) { try phone.importMacStore(from: mac) }
        #expect(try phone.counts() == got)
        // and the Mac's file is read, not changed
        let after = try MemoryDB(path: mac.path)
        #expect(try after.query("SELECT COUNT(*) FROM facts")[0][0].int == 1)
        after.close()
        opened.close()
        phone.close()
    }

    // MARK: speed

    static let names = ["Wren", "Ollie", "Pip", "Mara", "Joss", "Ivo", "Lark", "Bree", "Cass", "Dell"]
    static let things = ["coffee", "rowing", "the bakery", "his bike", "the garden", "chess", "the van", "the train",
                         "his knee", "the allotment", "sourdough", "the choir", "jazz", "the harbour", "his laptop"]
    static let verbs = ["likes", "fixed", "talked about", "hates", "misses", "booked", "painted", "sold", "found", "lost"]

    static func p95(_ samples: [Double]) -> Double {
        let sorted = samples.sorted()
        return sorted[min(sorted.count - 1, Int((Double(sorted.count) * 0.95).rounded(.up)) - 1)]
    }

    /// This thread's CPU time in nanoseconds: the work it did, not the time it waited for a core (CLOCK_THREAD_CPUTIME_ID,
    /// on Glibc and Darwin). recall and learnFrom run on the calling thread (one lock, synchronous SQLite), so it sees all
    /// their work.
    static func threadCPU() -> UInt64 {
        var ts = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &ts)
        return UInt64(ts.tv_sec) * 1_000_000_000 + UInt64(ts.tv_nsec)
    }

    /// Fixed work to time beside a speed pass (ci-green, printed only): it walks 16 MB a cache line at a time and mixes
    /// what it reads, as recall's SQLite reads do, so a runner that is slower at memory or at arithmetic is slower here
    /// too. Its thread CPU time in ms: the median of 9 tries.
    static func reference() -> Double {
        var x: UInt64 = 0x9E37_79B9_7F4A_7C15
        let tries: [Double] = (0..<9).map { _ in
            let c0 = threadCPU()
            for i in stride(from: 0, to: referenceBlock.count, by: 8) { x = (x ^ referenceBlock[i]) &* 6_364_136_223_846_793_005 }
            return Double(threadCPU() - c0) / 1e6
        }
        precondition(x != 1)  // keeps the loop from being optimised away
        return tries.sorted()[4]
    }
    private static let referenceBlock: [UInt64] = (0..<(2 << 20)).map { UInt64($0) &* 0x2545_F491_4F6C_DD1D }

    /// A clock that silently read 0 would pass any CPU bar: the thread CPU clock moves with work, and more with more.
    @Test("the thread CPU clock moves with work, and more with more work")
    func threadCPUClockMoves() {
        func spin(_ n: Int) -> UInt64 {
            var x: UInt64 = 0x9E37_79B9_7F4A_7C15
            let c0 = Self.threadCPU()
            for i in 0..<n { x = (x &* 6_364_136_223_846_793_005) &+ UInt64(truncatingIfNeeded: i) }
            let c1 = Self.threadCPU()
            #expect(x != 1)  // keeps the loop from being optimised away
            return c1 - c0
        }
        let short = (0..<3).map { _ in spin(2_000_000) }.min()!
        let long = (0..<3).map { _ in spin(20_000_000) }.min()!
        #expect(short > 0, "the thread CPU clock read no time for a busy loop")
        #expect(long > short * 3, "ten times the loop read \(long) ns against \(short) ns")
    }

    /// Measured: `swift test -c release --filter MemoryStoreTests/speed` (the bar); the debug run guards it loosely.
    @Test("recall and filing with 10,000 facts and 5,000 turns: CPU p95 at most 20 ms each (release build)")
    func speed() throws {
        let home = try Self.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        var now = Self.monday
        let store = try MemoryStore(path: home.appendingPathComponent("memory.sqlite3"), keepTurns: 5000, maxFacts: 12_000,
                                    clock: { now }, zone: Self.zone)
        // fill her: 10,000 facts, 5,000 turns (made-up sentences)
        for i in 0..<10_000 {
            let text = "He \(Self.verbs[i % 10]) \(Self.things[(i / 10) % 15]) with \(Self.names[(i / 150) % 10]) on visit \(i)."
            try store.learn(key: "fill:\(i)", kind: "said", text: text, at: Self.monday - Double(10_000 - i) * 60)
        }
        for i in 0..<5_000 {
            try store.addTurn(turnId: "fill-\(i)", userText: "Filler line \(i) about \(Self.things[i % 15]).", replyText: "Mm.",
                              replyRaw: "[casual_neutral]\"Mm.\"", at: Self.monday - Double(5_000 - i) * 60)
        }
        #expect(try store.counts() == (5_000, 10_000))
        let messages = ["How was the bakery with Wren?", "Did I tell you about my knee?", "What's new with Ollie?",
                        "I'm going rowing on Saturday.", "Morning, Amika.", "Remember the jazz night?",
                        "My sister Mara is moving to Leeds next Friday.", "I hate the train lately."]
        var recall: [Double] = [], filing: [Double] = []
        var recallCPU: [Double] = [], filingCPU: [Double] = []  // the thread's CPU time: what a busy runner cannot add to
        var found = 0
        func pass(from first: Int) throws {
            recall = []
            filing = []
            recallCPU = []
            filingCPU = []
            for round in first..<(first + 200) {
                now += 300
                let message = messages[round % messages.count] + " (\(round))"
                let t0 = DispatchTime.now().uptimeNanoseconds, c0 = Self.threadCPU()
                found += try store.recall(message).facts.count
                let t1 = DispatchTime.now().uptimeNanoseconds, c1 = Self.threadCPU()
                try store.addTurn(turnId: "speed-\(round)", userText: message, replyText: "Oh?", replyRaw: "[casual_neutral]\"Oh?\"")
                _ = try store.learnFrom(message)
                let t2 = DispatchTime.now().uptimeNanoseconds, c2 = Self.threadCPU()
                if round >= first + 10 {  // after the first ten (caches warm, as in a conversation)
                    recall.append(Double(t1 - t0) / 1e6)
                    filing.append(Double(t2 - t1) / 1e6)
                    recallCPU.append(Double(c1 - c0) / 1e6)
                    filingCPU.append(Double(c2 - c1) / 1e6)
                }
            }
        }
        try pass(from: 0)
        let r95 = Self.p95(recall), f95 = Self.p95(filing)
        #if DEBUG
        let build = "debug"
        #else
        let build = "release"
        #endif
        print(String(format: "MEMORY-SPEED (%@ build, %d facts, %d turns, %d rounds): recall p50 %.2f ms p95 %.2f ms max %.2f ms; "
                     + "filing p50 %.2f ms p95 %.2f ms max %.2f ms", build, try store.counts().facts, try store.counts().turns,
                     recall.count, recall.sorted()[recall.count / 2], r95, recall.max()!, filing.sorted()[filing.count / 2], f95,
                     filing.max()!))
        #expect(found > 400)  // she did find things: about two facts and more a message
        #if DEBUG
        // The bar is the release build's (what the app ships); a debug build is about 3.5 times slower here: this
        // only keeps a slip from going unseen in the debug `swift test` that CI runs.
        // One pass on a shared CI runner read 71, 107 and 121 ms on code within a fifth of each other (F-build-107):
        // the tripwire takes the calmest of up to three passes, so a neighbour's load does not decide it. The bar itself
        // (20 ms, release) is one pass, unchanged, and CI's phone-memory job runs it.
        // Only a pass over the bound is taken again, up to twice: a long test holds one of the runner's few threads,
        // and three passes every time starved other suites on a slow CI runner (Swift coverage 47597904829).
        // The bound is wide on purpose (250 ms and 80 ms; a quiet debug pass reads about 30 ms and 5 ms): on a machine
        // busy with other work the calmest of three still read 102.5 ms (crisis-reach's check_all 13). It trips on a
        // slowdown of several times, which is what it is for.
        var calmR = r95, calmF = f95, passes = 1
        while passes < 3, calmR > 250 || calmF > 80 {
            try pass(from: passes * 200)
            calmR = min(calmR, Self.p95(recall))
            calmF = min(calmF, Self.p95(filing))
            passes += 1
        }
        print(String(format: "MEMORY-SPEED (debug, calmest of %d pass(es)): recall p95 %.2f ms; filing p95 %.2f ms", passes, calmR, calmF))
        #expect(calmR <= 250, "recall p95 \(calmR) ms (debug, calmest of \(passes) passes)")
        #expect(calmF <= 80, "filing p95 \(calmF) ms (debug, calmest of \(passes) passes)")
        #else
        // The lead (after the scheduled run on a59ac1a9 read recall p95 25.43 ms, p50 8.15, where b9ba322f reads 10.78 ms
        // and p50 4.9 on a quiet machine): this job gates main, so runner noise must not fail it. Three passes of 190
        // timed rounds each, and the bar on the best pass's p95: noise only ever adds time.
        // The bar (20 ms, unchanged) is on the thread's CPU time (the lead, after scheduled run 49441321361 read wall
        // p95 23.93 ms best of 3 on the same sha that read 15.30 two days before): with every core of a 4-core machine
        // busy, wall p95 read 17.7-32.1 ms a pass (best of 7 still 25.0 with 8 busy loops) while CPU p95 read 9.7-13.8 in
        // every pass, quiet or loaded. More work is more CPU, so a slower recall still fails; waiting for a core does not.
        // Wall time is still printed, and fails past 60 ms (best of 3), so a stall that is not CPU (a lock, the disk)
        // cannot hide behind the CPU bar.
        // ci-green: two more passes and a reference beside each, printed only, for the lead to rule on the 20 ms bar.
        // The gate above is unchanged (the best of the first three). On the lead's runs one job's passes read 10.63 to
        // 23.89 ms (run 50298480551) and a run failed on 28.43, 23.49, 24.23 (50387419750), where a quiet Linux box
        // reads three equal passes (10.35, 10.25, 10.28). The reference is fixed work timed the same way right after
        // each pass (Self.reference): if the runner is slower, it is slower too, so recall's p95 over it says whether
        // recall did more work. MEMORY-SPREAD prints both.
        var recalls = [r95], filings = [f95]
        var recallsCPU = [Self.p95(recallCPU)], filingsCPU = [Self.p95(filingCPU)]
        var references = [Self.reference()]
        for second in 1..<5 {
            try pass(from: second * 200)
            recalls.append(Self.p95(recall))
            filings.append(Self.p95(filing))
            recallsCPU.append(Self.p95(recallCPU))
            filingsCPU.append(Self.p95(filingCPU))
            references.append(Self.reference())
        }
        func list(_ v: [Double]) -> String { v.map { String(format: "%.2f", $0) }.joined(separator: ", ") }
        let ratios = zip(recallsCPU, references).map { $0 / $1 }
        print(String(format: "MEMORY-SPREAD (release, 5 passes): recall p95 CPU ms %@; reference CPU ms %@; recall over reference %@; "
                     + "best of 5 %.2f ms; the gate reads the first 3", list(recallsCPU), list(references), list(ratios),
                     recallsCPU.min()!))
        let gate = 0..<3
        let bestR = recalls[gate].min()!, bestF = filings[gate].min()!, cpuR = recallsCPU[gate].min()!, cpuF = filingsCPU[gate].min()!
        print(String(format: "MEMORY-SPEED (release, best of 3 passes): recall p95 CPU %.2f ms (passes %@), wall %.2f ms (passes %@); "
                     + "filing p95 CPU %.2f ms (passes %@), wall %.2f ms (passes %@)",
                     cpuR, list(Array(recallsCPU[gate])), bestR, list(Array(recalls[gate])), cpuF, list(Array(filingsCPU[gate])), bestF,
                     list(Array(filings[gate]))))
        #expect(cpuR <= 20, "recall CPU p95 \(cpuR) ms (best of \(Array(recallsCPU[gate])))")
        #expect(cpuF <= 20, "filing CPU p95 \(cpuF) ms (best of \(Array(filingsCPU[gate])))")
        #expect(bestR <= 60, "recall wall p95 \(bestR) ms (best of \(Array(recalls[gate]))): a stall the CPU time does not show")
        #expect(bestF <= 60, "filing wall p95 \(bestF) ms (best of \(Array(filings[gate]))): a stall the CPU time does not show")
        #endif
        store.close()
    }
}
