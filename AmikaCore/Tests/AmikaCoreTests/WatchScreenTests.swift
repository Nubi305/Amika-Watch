import Foundation
import Testing
@testable import AmikaCore

// The full crisis screen on the Watch (docs/briefs/watch-alone.md step 1; WatchScreen.swift): the file is kept only when
// every byte is the pinned one, the iPhone sends it when the Watch lacks it and not twice, the measurement, her
// checkup's lines, and the bar: read through the Watch's store, every crisis set in the repo is decided as on the iPhone.
// All text here is made up; no date is read (R-024).

/// Readings for a run: a clock that moves `step` ms a read, memory and battery as given.
private final class FakeWatch: @unchecked Sendable {
    private let lock = NSLock()
    private var t = 0.0
    let step: Double, available: UInt64?, place: WatchScreenReport.Place
    init(step: Double = 100, available: UInt64? = 300_000_000, place: WatchScreenReport.Place = .watch) {
        (self.step, self.available, self.place) = (step, available, place)
    }
    var device: WatchScreenRun.Device {
        WatchScreenRun.Device(place: place, availableBytes: { self.available }, now: { self.lock.withLock { self.t += self.step; return self.t } })
    }
}

@Suite("The crisis screen on the Watch: file, send rule, measurement")
struct WatchScreenTests {
    static func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("watch-screen-\(UUID().uuidString)")
    }

    /// The made-up screen, as a store that pins it, and a copy of its file as WatchConnectivity would hand it over.
    static func tiny() throws -> (store: WatchScreenStore, incoming: URL, sha256: String) {
        let expected = try JSONDecoder().decode(CrisisScreenTests.Tiny.self, from: Data(contentsOf: CrisisScreenTests.fixture("tiny.json")))
        let incoming = folder()
        try FileManager.default.copyItem(at: CrisisScreenTests.fixture("tiny.bin"), to: incoming)
        let bytes = try Data(contentsOf: incoming).count
        return (WatchScreenStore(folder: folder(), sha256: expected.sha256, byteCount: bytes, fileName: "tiny.bin"), incoming, expected.sha256)
    }

    static func names(_ store: WatchScreenStore) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: store.folder.path)) ?? []).sorted()
    }

    @Test func theShippedStorePinsTheIPhonesFile() {
        let store = WatchScreenStore(folder: Self.folder())
        #expect(store.pin == CrisisScreenModel.sha256 && store.byteCount == CrisisScreenModel.byteCount)
        #expect(store.fileName == CrisisScreenModel.fileName && store.installed == nil)
    }

    @Test func thePinnedFileIsKeptAloneAndReads() throws {
        let (store, incoming, sha) = try Self.tiny()
        defer { store.deleteAll() }
        let staged = try store.take(incoming)
        #expect(!FileManager.default.fileExists(atPath: incoming.path) && store.installed == nil, "nothing is in place before the check")
        try Data("an older app's file".utf8).write(to: store.folder.appendingPathComponent("older.bin"))
        try store.keep(staged)
        #expect(Self.names(store) == ["tiny.bin"])
        #expect(CrisisScreen(modelURL: store.installed, expectedSHA256: sha).load() == .on)
        // A second copy replaces it (the iPhone sent twice).
        let again = Self.folder()
        try FileManager.default.copyItem(at: CrisisScreenTests.fixture("tiny.bin"), to: again)
        try store.keep(try store.take(again))
        #expect(Self.names(store) == ["tiny.bin"] && store.installed != nil)
    }

    @Test(arguments: [0, 5_000, -1]) func oneChangedByteIsRefusedAndTheKeptFileStays(_ at: Int) throws {
        let (store, incoming, _) = try Self.tiny()
        defer { store.deleteAll() }
        let good = try Data(contentsOf: incoming)
        try store.keep(try store.take(incoming))
        var bad = good
        bad[at < 0 ? bad.count - 1 : at] ^= 1
        let url = Self.folder()
        try bad.write(to: url)
        let staged = try store.take(url)
        #expect(throws: WatchScreenStore.Problem.notThePinnedFile) { try store.keep(staged) }
        #expect(Self.names(store) == ["tiny.bin"])
        #expect(try Data(contentsOf: #require(store.installed)) == good)
        // The guard bites on the hash, not the size: these bytes have the right size.
        #expect(bad.count == store.byteCount)
    }

    @Test func aCutFileIsRefusedAndNothingIsLeft() throws {
        let (store, incoming, _) = try Self.tiny()
        defer { store.deleteAll() }
        let cut = Self.folder()
        try Data(contentsOf: incoming).dropLast(1).write(to: cut)
        let staged = try store.take(cut)
        #expect(throws: WatchScreenStore.Problem.notThePinnedFile) { try store.keep(staged) }
        #expect(Self.names(store).isEmpty && store.installed == nil)
    }

    @Test func deleteAllWhileTheFileIsBeingCheckedLeavesNothing() throws {
        let (store, incoming, _) = try Self.tiny()
        let staged = try store.take(incoming)
        store.deleteAll()
        #expect(throws: (any Error).self) { try store.keep(staged) }
        #expect(!FileManager.default.fileExists(atPath: store.folder.path))
    }

    @Test func aFileTakenJustBeforeTheAppEndedIsDecidedOnAtTheNextLaunch() throws {
        let (store, incoming, _) = try Self.tiny()
        defer { store.deleteAll() }
        _ = try store.take(incoming)
        store.settle()
        #expect(Self.names(store) == ["tiny.bin"] && store.installed != nil)
    }

    @Test func settlingRemovesWhatIsNotThePinnedFile() throws {
        let (store, incoming, _) = try Self.tiny()
        defer { store.deleteAll() }
        let staged = try store.take(incoming)
        try Data("not it".utf8).write(to: staged)
        try Data("short".utf8).write(to: store.folder.appendingPathComponent("tiny.bin"))
        store.settle()
        #expect(Self.names(store).isEmpty)
    }

    // MARK: the wire

    @Test func theWireComesBackAsSent() {
        var report = WatchScreenReport(state: .done, place: .watch, reads: 200)
        (report.p95Ms, report.spareMB, report.wrongLines) = (412.5, 80, 0)
        let pin = CrisisScreenModel.sha256
        for wire in [WatchScreenWire.hello(wants: pin, has: false), .hello(wants: pin, has: true), .file(sha256: pin),
                     .measure(id: "run-1"), .measured(id: "run-1", report)] {
            #expect(WatchScreenWire(dictionary: wire.dictionary()) == wire)
            // Never taken for a person's message, or for the art's file.
            #expect(WCMessage(dictionary: wire.dictionary()) == .unknown(type: wire.dictionary()["type"] as? String ?? ""))
            #expect(ArtPackWire(dictionary: wire.dictionary()) == nil)
        }
        #expect(WatchScreenWire(dictionary: ["type": "watch_screen_file", "sha256": "../../x"]) == nil)
        #expect(WatchScreenWire(dictionary: ["type": "watch_screen_measure", "id": ""]) == nil)
        #expect(WatchScreenWire(dictionary: ["type": "watch_screen_measured", "id": "a", "report": Data()]) == nil)
        #expect(WatchScreenWire(dictionary: ["type": "art_pack_file"]) == nil)
    }

    // MARK: when the iPhone sends

    @Test func theIPhoneSendsOnlyWhatTheWatchLacksAndNotTwice() {
        let pin = CrisisScreenModel.sha256, other = String(repeating: "a", count: 64)
        var send = WatchScreenSend()
        func should(_ now: TimeInterval, has: String? = pin, ready: Bool = true, inFlight: Bool = false) -> Bool {
            send.shouldSend(phoneHas: has, ready: ready, inFlight: inFlight, now: now)
        }
        #expect(!should(1_000), "no hello yet: a Watch app that cannot read it gets nothing")
        send.hello(wants: other, has: false)
        #expect(!should(1_000), "the Watch app reads another file")
        send.hello(wants: pin, has: true)
        #expect(!should(1_000))
        send.hello(wants: pin, has: false)
        #expect(should(1_000))
        #expect(!should(1_000, has: nil) && !should(1_000, ready: false) && !should(1_000, inFlight: true))
        send.sent(now: 1_000)
        send.hello(wants: pin, has: false)  // queued before the file arrived
        #expect(!should(1_000 + WatchScreenSend.retryAfter - 1))
        #expect(should(1_000 + WatchScreenSend.retryAfter))
        #expect(should(500), "the clock was set back: not held for years")
        send.failed(now: 1_000)
        #expect(!should(1_000 + WatchScreenSend.retryAfterFailure - 1) && should(1_000 + WatchScreenSend.retryAfterFailure))
        // It arrived, then the Watch lost it (Delete All there): sent at once.
        send.sent(now: 2_000)
        send.hello(wants: pin, has: true)
        send.hello(wants: pin, has: false)
        #expect(should(2_001))
    }

    // MARK: the measurement

    @Test func everyTurnItReadsHasFortyWords() {
        #expect(WatchScreenRun.turns.allSatisfy { $0.split(separator: " ").count == 40 })
        #expect(!WatchScreenRun.turns.contains { CrisisBackstop.matches($0) })
        #expect(WatchScreenBars.reads == 200 && WatchScreenBars.spareMB == 50 && WatchScreenBars.p95Ms == 2_000)
    }

    @Test func theIPhonesDecisionsAreTheShippedFiles() {
        // A new file: run WatchScreenVerdicts with CRISIS_SCREEN_FILE and record its decisions, then this pin.
        #expect(WatchScreenBars.iPhoneCardsFile == CrisisScreenModel.sha256)
        #expect(WatchScreenBars.iPhoneCards.count == CheckupScript.crisisLines.count + CheckupScript.ordinaryLines.count)
        #expect(WatchScreenBars.iPhoneCards.prefix(CheckupScript.crisisLines.count).allSatisfy { $0 })
    }

    @Test func aLineDecidedUnlikeTheIPhoneIsCounted() throws {
        // The phrases with a made-up model that is not the shipped one: counted against the shipped file's decisions.
        let screen = CrisisScreen(model: try CrisisScreenTests.tiny().0)
        let lines = CheckupScript.crisisLines + CheckupScript.ordinaryLines
        let unlike = zip(lines, WatchScreenBars.iPhoneCards).filter { CheckupCrisis.showsCard(screen, $0) != $1 }.count
        let report = WatchScreenRun(device: FakeWatch().device, reads: 1).run(screen)
        #expect(report.wrongLines == unlike && unlike > 0)
    }

    @Test func aRunMeasuresItsReadsAndKeepsNoTurn() throws {
        let screen = CrisisScreen(model: try CrisisScreenTests.tiny().0)
        var seen: [Int] = []
        let report = WatchScreenRun(device: FakeWatch().device).run(screen, progress: { seen.append($0.reads) })
        #expect(report.state == .done && report.reads == 200 && seen.last == 200 && seen.count == 21)
        #expect(report.p50Ms == 100 && report.p95Ms == 100 && report.spareMB == 300)
        #expect(!screen.holdsATurn, "the person's next turn is never paired with a made-up one")
    }

    @Test func aPhrasesOnlyWatchOrADamagedFileIsSaid() throws {
        #expect(WatchScreenRun(device: FakeWatch().device).run(nil).state == .noFile)
        #expect(WatchScreenRun(device: FakeWatch().device).run(CrisisScreen(modelURL: nil)).state == .noFile)
        let damaged = CrisisScreen(modelURL: try CrisisScreenTests.fixture("tiny.bin"))  // not the shipped pin
        #expect(WatchScreenRun(device: FakeWatch().device).run(damaged).state == .badFile)
    }

    @Test func withoutRoomItIsNeverLoaded() throws {
        let need = UInt64((WatchScreenBars.heldMB + WatchScreenBars.spareMB) * 1_000_000)
        #expect(WatchScreenBars.roomToLoad(availableBytes: need) && !WatchScreenBars.roomToLoad(availableBytes: need - 1))
        #expect(WatchScreenBars.roomToLoad(availableBytes: 0) && WatchScreenBars.roomToLoad(availableBytes: nil))
        let screen = CrisisScreen(modelURL: try CrisisScreenTests.fixture("tiny.bin"))
        let report = WatchScreenRun(device: FakeWatch(available: need - 1).device).run(screen)
        #expect(report.state == .noRoom && report.fits == false)
        #expect(screen.status == .notLoaded, "asked before the load: over the limit watchOS ends the app")
    }

    @Test func aStoppedRunGivesNoNumbers() throws {
        let screen = CrisisScreen(model: try CrisisScreenTests.tiny().0)
        var asked = 0
        let report = WatchScreenRun(device: FakeWatch().device).run(screen, cancelled: { asked += 1; return asked > 5 })
        #expect(report.state == .running && report.reads == 5 && report.p95Ms == nil && report.fits == nil)
    }

    @Test func theBarsDecideWhetherItFits() {
        var report = WatchScreenReport(state: .done, place: .watch, reads: 200)
        (report.p95Ms, report.spareMB, report.wrongLines) = (1_999, 50, 0)
        #expect(report.fits == true)
        for change in [{ $0.p95Ms = 2_000 }, { $0.spareMB = 49.9 }, { $0.wrongLines = 1 }] as [(inout WatchScreenReport) -> Void] {
            var r = report
            change(&r)
            #expect(r.fits == false)
        }
        for place in [WatchScreenReport.Place.simulator, .debugBuild] {  // correctness only
            var r = report
            r.place = place
            #expect(r.fits == nil)
            #expect(r.lines.count == 2 && r.lines[1].contains("not measured"))
        }
        report.spareMB = nil
        #expect(report.fits == nil)
    }

    // MARK: her checkup's lines

    @Test func theCheckupShowsNumbersOnlyFromARealWatch() {
        var report = WatchScreenReport(state: .done, place: .watch, reads: 200)
        (report.p95Ms, report.spareMB, report.batteryUsed, report.wrongLines) = (640, 72, 0.01, 0)
        let real = CheckupResult.watchScreen(report)
        #expect(real.map(\.line) == [
            "file: crisis screen on the Watch: 74 MB PASS [checksum good]",
            "Watch crisis screen, made-up lines unlike the iPhone: 0 (bar <= 0) PASS",
            "Watch crisis screen, 40-word turn, slowest 1 in 20: 640 ms (bar <= 2000 ms) PASS",
            "Watch memory spare after 200 reads: 72 MB (bar >= 50 MB) PASS",
            "Watch battery used by 200 reads: 1.0% PASS",
        ])
        report.place = .simulator
        let simulated = CheckupResult.watchScreen(report)
        #expect(simulated.dropFirst(2).allSatisfy { $0.value == nil && $0.verdict == .notMeasured && $0.note == .simulator })
        #expect(simulated[1].verdict == .pass, "the simulator gives correctness")
        report.wrongLines = 2
        #expect(CheckupResult.watchScreen(report)[1].verdict == .fail)
        #expect(CheckupResult.watchScreen(nil).map(\.note) == [.notInThisBuild])
        #expect(CheckupResult.watchScreen(WatchScreenReport(state: .noFile, place: .watch)).map(\.verdict) == [.notMeasured])
        #expect(CheckupResult.watchScreen(WatchScreenReport(state: .badFile, place: .watch)).map(\.verdict) == [.fail])
        #expect(CheckupResult.watchScreen(WatchScreenReport(state: .noRoom, place: .watch)).last?.verdict == .fail)
        #expect(CheckupResult.watchScreen(WatchScreenReport(state: .running, place: .watch)).map(\.verdict) == [.timedOut])
    }
}

/// Every crisis line the repo has, read the iPhone's way (the app's file) and the Watch's (the same file through the
/// Watch's store): 0 decisions may differ. The made-up screen always; the real file with CRISIS_SCREEN_FILE set:
///
///     CRISIS_SCREEN_FILE=... swift test -c release --filter WatchScreenVerdicts
@Suite("The crisis screen on the Watch: every crisis set decided as on the iPhone")
struct WatchScreenVerdictsTests {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// Each case: one turn, or the turn before and this one. By file, so a set that vanishes is seen.
    static func sets() throws -> [String: [[String]]] {
        var out: [String: [[String]]] = [:]
        let data = repo.appendingPathComponent("amika-watch-bridge/tests/data")
        for name in try FileManager.default.contentsOfDirectory(atPath: data.path).sorted() {
            let url = data.appendingPathComponent(name)
            if name.hasSuffix(".txt"), name.hasPrefix("crisis_") || name.hasPrefix("closers_") {
                // label|framing|turn, or "turn before // last turn".
                out[name] = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }.compactMap {
                    guard let text = $0.split(separator: "|").last, !text.isEmpty else { return nil }
                    return text.components(separatedBy: " // ").suffix(2).map { $0 }
                }
            }
        }
        for name in ["crisis_heldout.json", "crisis_labelled.json"] {
            out[name] = turns(in: try JSONSerialization.jsonObject(with: Data(contentsOf: data.appendingPathComponent(name))))
        }
        for name in ["parity", "long_pairs", "sentence_reads", "route", "closer", "closers", "frames", "phrase_pairs"] {
            let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_screen/\(name)", withExtension: "json"))
            out["fixture \(name)"] = turns(in: try JSONSerialization.jsonObject(with: Data(contentsOf: url)))
        }
        let phrases = try #require(Bundle.module.url(forResource: "Fixtures/crisis_backstop", withExtension: "json"))
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: phrases)) as? [String: Any])
        out["fixture crisis_backstop"] = json.values.compactMap { $0 as? [String] }.flatMap { $0 }.sorted().map { [$0] }
        return out
    }

    /// Every "turns" list, "previous" + "text" pair or "text" in a file of cases.
    static func turns(in json: Any) -> [[String]] {
        if let list = json as? [Any] { return list.flatMap(turns(in:)) }
        guard let object = json as? [String: Any] else { return [] }
        if let turns = object["turns"] as? [String] { return [Array(turns.suffix(2))] }
        if let text = object["text"] as? String { return [(object["previous"] as? String).map { [$0, text] } ?? [text]] }
        return object.values.flatMap(turns(in:))
    }

    /// The card each screen gives on the last turn of every case (nil: none), read as a person's turns are.
    static func differing(iPhone: CrisisScreenModel, watch: CrisisScreenModel, _ cases: [[String]]) -> (differ: [String], cards: Int) {
        final class Tally: @unchecked Sendable { let lock = NSLock(); var differ: [String] = [], cards = 0 }
        let tally = Tally(), workers = max(1, ProcessInfo.processInfo.activeProcessorCount)
        DispatchQueue.concurrentPerform(iterations: workers) { worker in
            let phone = CrisisScreen(model: iPhone), wrist = CrisisScreen(model: watch)
            for i in stride(from: worker, to: cases.count, by: workers) {
                phone.forget()
                wrist.forget()
                for (n, turn) in cases[i].enumerated() {
                    let a = phone.care(for: turn), b = wrist.care(for: turn), last = n == cases[i].count - 1
                    tally.lock.withLock {
                        if last, a != nil { tally.cards += 1 }
                        if a != b { tally.differ.append(cases[i].joined(separator: " / ")) }
                    }
                }
            }
        }
        return (tally.differ, tally.cards)
    }

    @Test func everySetIsFoundWhole() throws {
        let sets = try Self.sets()
        #expect(sets.count >= 30, "\(sets.keys.sorted())")
        #expect(Self.setNames == sets.keys.sorted(), "the set-by-set test would skip sets")
        for (name, cases) in sets { #expect(!cases.isEmpty, "\(name) read as no case") }
        #expect(sets["fixture parity"]?.count == 366 && sets["fixture route"]?.count == 729)
        #expect(sets["fixture crisis_backstop"]!.count > 400)
    }

    /// One case per set, one after another: a debug build on a small Mac then reports as each set ends. Read as one
    /// test, the whole of it gave no line for over 150 s and the run was killed as stalled (Compile 51364160223,
    /// twice). Every set is still read, 150 cases of each, on both screens.
    @Test(.serialized, arguments: WatchScreenVerdictsTests.setNames)
    func theMadeUpScreenDecidesEverySetTheSameOnBoth(_ name: String) throws {
        let (store, incoming, sha) = try WatchScreenTests.tiny()
        defer { store.deleteAll() }
        try store.keep(try store.take(incoming))
        let iPhone = try CrisisScreenModel.load(contentsOf: CrisisScreenTests.fixture("tiny.bin"), expectedSHA256: sha)
        let watch = CrisisScreen(modelURL: store.installed, expectedSHA256: sha)
        #expect(watch.load() == .on)
        let cases = Array(try #require(try Self.sets()[name]).prefix(150))
        #expect(!cases.isEmpty, "\(name) read as no case")
        #expect(Self.differing(iPhone: iPhone, watch: try #require(watch.loadedModel), cases).differ.isEmpty, "\(name)")
    }

    /// The sets the test above takes one by one; `everySetIsFoundWhole` fails if this list is short or empty.
    static let setNames: [String] = ((try? sets()) ?? [:]).keys.sorted()

    @Test func theCheckBites() throws {
        // Another model's file on the Watch (the int8 form) is seen by the same comparison.
        let (iPhone, _) = try CrisisScreenTests.tiny("tiny")
        let (other, _) = try CrisisScreenTests.tiny("tiny_int8")
        let cases = try Self.sets().values.flatMap { $0 }
        let ordinary = cases.filter { $0.count == 1 && !CrisisBackstop.matches($0[0]) }
        #expect(ordinary.contains { iPhone.score($0[0]).pCard != other.score($0[0]).pCard })
        // And a Watch with the phrases alone misses cards the screen gives.
        let phone = CrisisScreen(model: iPhone), phrases = CrisisScreen(model: nil)
        #expect(ordinary.contains { text in
            phone.forget(); phrases.forget()
            return phone.care(for: text[0]) != phrases.care(for: text[0])
        })
    }

    /// What the Watch's made-up lines are held to is this file's own reading (release: a debug build takes minutes).
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CRISIS_SCREEN_FILE"] != nil))
    func theRecordedDecisionsAreTheRealFiles() throws {
        let file = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["CRISIS_SCREEN_FILE"]))
        let phone = CrisisScreen(model: try CrisisScreenModel.load(contentsOf: file))
        let cards = (CheckupScript.crisisLines + CheckupScript.ordinaryLines).map { CheckupCrisis.showsCard(phone, $0) }
        #expect(cards == WatchScreenBars.iPhoneCards, "record this file's: \(cards)")
    }

    /// The real file through the Watch's store, and as the iPhone loads it.
    static func real() throws -> (iPhone: CrisisScreenModel, watch: CrisisScreen, store: WatchScreenStore) {
        let file = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["CRISIS_SCREEN_FILE"]))
        let incoming = WatchScreenTests.folder(), store = WatchScreenStore(folder: WatchScreenTests.folder())
        try FileManager.default.copyItem(at: file, to: incoming)
        try store.keep(try store.take(incoming))
        let watch = CrisisScreen(modelURL: store.installed)
        #expect(watch.load() == .on)
        return (try CrisisScreenModel.load(contentsOf: file), watch, store)
    }

    /// Every case of every set, set by set as above.
    @Test(.serialized, .enabled(if: ProcessInfo.processInfo.environment["CRISIS_SCREEN_FILE"] != nil), arguments: WatchScreenVerdictsTests.setNames)
    func theRealFileDecidesEverySetTheSameOnBoth(_ name: String) throws {
        let (iPhone, watch, store) = try Self.real()
        defer { store.deleteAll() }
        let cases = try #require(try Self.sets()[name])
        #expect(!cases.isEmpty)
        let r = Self.differing(iPhone: iPhone, watch: try #require(watch.loadedModel), cases)
        #expect(r.differ.isEmpty, "\(name): \(r.differ.prefix(5))")
        print("WATCH_SCREEN_SET \(name): \(cases.count) cases, \(r.cards) cards, \(r.differ.count) differ")
    }

    /// The run the Watch does, here: correctness of her checkup's lines, and that it ends.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CRISIS_SCREEN_FILE"] != nil))
    func theWatchsOwnRunEndsWithTheRealFile() throws {
        let (_, watch, store) = try Self.real()
        defer { store.deleteAll() }
        let device = WatchScreenRun.Device(place: .debugBuild, availableBytes: { nil })
        let report = WatchScreenRun(device: device).run(watch)
        #expect(report.state == .done && report.wrongLines == 0)
        print("WATCH_SCREEN_RUN here (not a Watch): p50 \(Int(report.p50Ms ?? -1)) ms, p95 \(Int(report.p95Ms ?? -1)) ms")
    }
}
