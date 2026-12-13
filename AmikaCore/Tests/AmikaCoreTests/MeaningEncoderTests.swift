import Foundation
import Testing
@testable import AmikaCore

// MeaningEncoder on the made-up screen (Fixtures/crisis_screen/tiny.bin) and made-up factors (Fixtures/meaning,
// tools/export_meaning_factors.py --tiny): the Python MeaningModel's vectors on 222 made-up texts (empty, one word,
// over the token limit up to the most windows, emoji, other scripts, the screen's `prepare` cases), the refusals, and
// the gate that lets the crisis screen go first. The real files: MeaningRealFilesTests.

struct MeaningFixture: Decodable {
    struct Text: Decodable { var text: String; var windows: Int; var vector: [Float] }
    var screen_sha256: String
    var factors_sha256: String
    var texts: [Text]
}

func meaningFixtureURL(_ name: String, _ ext: String) throws -> URL {
    try #require(Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: ext))
}

func meaningCosine(_ a: [Float], _ b: [Float]) -> Float {
    var dot: Float = 0, na: Float = 0, nb: Float = 0
    for i in a.indices { dot += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
    return na == 0 && nb == 0 ? 1 : dot / (na.squareRoot() * nb.squareRoot())
}

/// The made-up screen and factors, read as the app reads the real ones.
func tinyMeaning(gate: ScreenFirstGate = ScreenFirstGate()) throws -> (MeaningEncoder, MeaningFixture) {
    let fixture = try JSONDecoder().decode(MeaningFixture.self,
                                           from: Data(contentsOf: meaningFixtureURL("meaning/tiny_vectors", "json")))
    let screenURL = try meaningFixtureURL("crisis_screen/tiny", "bin")
    let model = try CrisisScreenModel.load(contentsOf: screenURL, expectedSHA256: fixture.screen_sha256)
    let encoder = try MeaningEncoder(model: model, screenFile: screenURL,
                                     factors: try meaningFixtureURL("meaning/tiny_factors", "bin"),
                                     expectedSHA256: fixture.factors_sha256, gate: gate)
    return (encoder, fixture)
}

@Suite("Meaning vectors: the made-up model against the Python MeaningModel")
struct MeaningEncoderTests {
    @Test func everyTextMatchesPythonsVector() throws {
        let (encoder, fixture) = try tinyMeaning()
        #expect(fixture.texts.count >= 200)
        var worst: Float = 1
        for row in fixture.texts {
            #expect(encoder.windows(row.text).count == row.windows, "\(row.text.prefix(40))")
            let v = encoder.vector(row.text)
            #expect(v.count == encoder.dimension)
            worst = min(worst, meaningCosine(v, row.vector))
        }
        #expect(worst >= 0.9999, "lowest cosine \(worst)")
    }

    @Test func theFixtureCoversTheBriefsCases() throws {
        let (_, fixture) = try tinyMeaning()
        let texts = fixture.texts.map(\.text)
        #expect(texts.contains(""))
        #expect(texts.contains("Biscuit"))
        #expect(fixture.texts.contains { $0.windows >= 2 } && fixture.texts.contains { $0.windows == CrisisScreenTokenizer.maxWindows })
        #expect(texts.contains { $0.unicodeScalars.contains { $0.properties.isEmojiPresentation } })
        #expect(texts.contains { $0.unicodeScalars.contains { (0x0400...0x04FF).contains($0.value) } })
        #expect(texts.contains { $0.contains("\u{2019}") } && texts.contains { $0.contains("\u{0000}") })
    }

    @Test func vectorsAreUnitLengthAndTheEmptyTextHasOne() throws {
        let (encoder, _) = try tinyMeaning()
        for text in ["", "a", "My sister lives in Leeds", String(repeating: "word ", count: 400)] {
            let v = encoder.vector(text)
            let norm = v.reduce(0) { $0 + $1 * $1 }.squareRoot()
            #expect(abs(norm - 1) < 1e-5, "\(text.prefix(20)): \(norm)")
        }
    }

    @Test func withNoFactorsItIsTheScreensOwnPooledVector() throws {
        let (encoder, _) = try tinyMeaning()
        let plain = MeaningEncoder(unadapted: encoder.model, gate: ScreenFirstGate())
        for text in ["My sister lives in Leeds", "", "Caf\u{00E9} \u{4E2D}"] {
            let ids = encoder.model.tokenizer.ids(CrisisScreenTokenizer.prepare(text))
            #expect(plain.embed(ids) == encoder.model.embed(ids))
        }
        // The factors change the vectors: the screen's merged weights are not what is read.
        let ids = encoder.model.tokenizer.ids("my sister")
        #expect(encoder.embed(ids) != encoder.model.embed(ids))
    }

    @Test func aLongTextIsTheMeanOfItsWindows() throws {
        let (encoder, _) = try tinyMeaning()
        let text = String(repeating: "the cafe remind me at home ", count: 60)
        let windows = encoder.windows(text)
        #expect(windows.count > 1 && windows.count <= CrisisScreenTokenizer.maxWindows)
        let expected = MeaningEncoder.unit(windows.map { encoder.embed($0) }, encoder.dimension)
        #expect(encoder.vector(text) == expected)
        #expect(windows == encoder.model.tokenizer.screenWindows(text))
    }

    @Test func theScreensModelIsSharedNotCopied() throws {
        let (encoder, _) = try tinyMeaning()
        // Same buffers: the layer weights the encoder reads are the screen's own arrays.
        for (mine, screens) in zip(encoder.layers, encoder.model.layers) {
            mine.qkv.w.withUnsafeBufferPointer { a in
                screens.qkv.w.withUnsafeBufferPointer { b in #expect(a.baseAddress == b.baseAddress) }
            }
            mine.ff1.w.withUnsafeBufferPointer { a in
                screens.ff1.w.withUnsafeBufferPointer { b in #expect(a.baseAddress == b.baseAddress) }
            }
            #expect(screens.qkv.low.isEmpty && mine.qkv.low.count == 3)
        }
    }

    @Test func otherBytesAreRefused() throws {
        let (encoder, fixture) = try tinyMeaning()
        let model = encoder.model
        let screen = try meaningFixtureURL("crisis_screen/tiny", "bin")
        let factors = try meaningFixtureURL("meaning/tiny_factors", "bin")
        #expect(throws: MeaningEncoder.LoadError.bad("sha256")) {
            try MeaningEncoder(model: model, screenFile: screen, factors: factors, gate: ScreenFirstGate())
        }
        let nowhere = FileManager.default.temporaryDirectory.appendingPathComponent("no-such-meaning-\(UUID()).bin")
        #expect(throws: MeaningEncoder.LoadError.missing) {
            try MeaningEncoder(model: model, screenFile: screen, factors: nowhere, expectedSHA256: fixture.factors_sha256, gate: ScreenFirstGate())
        }
        let data = try Data(contentsOf: factors)
        // Factors for another adapter than the screen file merged.
        #expect(throws: MeaningEncoder.LoadError.bad("adapter")) {
            try MeaningEncoder(model: model, screenAdapterSHA256: "3ad3fbaa", factors: data, gate: ScreenFirstGate())
        }
        // Not a factors file at all (the screen's own file).
        #expect(throws: MeaningEncoder.LoadError.bad("format")) {
            try MeaningEncoder(model: model, screenAdapterSHA256: "", factors: try Data(contentsOf: screen), gate: ScreenFirstGate())
        }
        // Cut short: a tensor out of the file.
        #expect(throws: MeaningEncoder.LoadError.self) {
            try MeaningEncoder(model: model, screenAdapterSHA256: "", factors: data.prefix(data.count - 200), gate: ScreenFirstGate())
        }
        // The int8 screen has the same shape and the same (made-up) adapter name: it pairs.
        let int8 = try meaningFixtureURL("crisis_screen/tiny_int8", "bin")
        #expect(try MeaningEncoder.adapterSHA256(ofScreenFile: int8) == "")
        #expect(throws: MeaningEncoder.LoadError.bad("screen")) { try MeaningEncoder.adapterSHA256(ofScreenFile: factors) }
    }

    @Test func vectorsAsyncAreTheSameAsReadNow() async throws {
        let (encoder, fixture) = try tinyMeaning()
        let texts = Array(fixture.texts.prefix(40).map(\.text))
        let got = try await encoder.vectors(texts)
        #expect(got == texts.map { encoder.vector($0) })
        #expect(try await encoder.vectors([]).isEmpty)
    }
}

/// A flag a test reads while another thread sets it.
final class MeaningFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func set() { lock.lock(); value = true; lock.unlock() }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
}

@Suite("Meaning vectors wait for the crisis screen")
struct MeaningGateTests {
    /// Holds the gate as a screening does, on a thread of its own, until `release` is signalled.
    static func holdScreen(_ gate: ScreenFirstGate, release: DispatchSemaphore) async throws {
        OffPool.start { gate.screen { release.wait() } }
        let start = Date()
        while !gate.screening && Date().timeIntervalSince(start) < 600 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(gate.screening)
    }

    @Test func noRowStartsWhileAScreeningRuns() async throws {
        let gate = ScreenFirstGate()
        let (encoder, _) = try tinyMeaning(gate: gate)
        let release = DispatchSemaphore(value: 0)
        try await Self.holdScreen(gate, release: release)
        let done = MeaningFlag()
        let task = Task { () throws -> [[Float]] in
            let v = try await encoder.vectors(["My sister lives in Leeds", "Hates coriander"])
            done.set()
            return v
        }
        // A check that something does NOT happen: the vectors wait while the screening holds the gate.
        try await Task.sleep(for: .milliseconds(300))
        #expect(!done.isSet)
        #expect(gate.step({ _ in 1 }) == nil)
        release.signal()
        let got = try await task.value
        #expect(done.isSet && got == ["My sister lives in Leeds", "Hates coriander"].map { encoder.vector($0) })
        #expect(!gate.screening && gate.step({ _ in 1 }) == 1)
    }

    @Test func aWaitingCallCanBeCancelled() async throws {
        let gate = ScreenFirstGate()
        let (encoder, _) = try tinyMeaning(gate: gate)
        let release = DispatchSemaphore(value: 0)
        try await Self.holdScreen(gate, release: release)
        let task = Task { try await encoder.vectors(["Allergic to peanuts"]) }
        task.cancel()
        await #expect(throws: CancellationError.self) { _ = try await task.value }
        release.signal()
        let start = Date()
        while gate.screening && Date().timeIntervalSince(start) < 600 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(!gate.screening)
    }

    /// crisis-reach: a crisis read never waits on meaning work. A step held mid-way (blocked on a semaphore) does not
    /// hold the screening up: it runs to its end while the step is still blocked, and the step is told to give way.
    @Test func aScreeningNeverWaitsForAStepAlreadyRunning() async throws {
        let gate = ScreenFirstGate()
        let inStep = DispatchSemaphore(value: 0), finishStep = DispatchSemaphore(value: 0), checked = DispatchSemaphore(value: 0)
        let toldToGiveWay = MeaningFlag(), screened = MeaningFlag()
        OffPool.start {
            _ = gate.step { giveWay -> Int? in
                inStep.signal()
                finishStep.wait()
                if giveWay() { toldToGiveWay.set() }
                checked.signal()
                return nil
            }
        }
        try await OffPool.run { inStep.wait() }
        // The screening runs while the step is still blocked inside: it would hang here if it waited for the step.
        try await OffPool.run {
            gate.screen {
                screened.set()
                finishStep.signal()
                checked.wait()
            }
        }
        #expect(screened.isSet && toldToGiveWay.isSet && !gate.screening)
    }

    @Test func aTurnHoldsMeaningBackAsAScreeningDoes() async throws {
        let gate = ScreenFirstGate()
        let (encoder, _) = try tinyMeaning(gate: gate)
        let hold = gate.beginTurn()
        #expect(gate.inTurn && gate.busy && !gate.screening)
        #expect(gate.step({ _ in 1 }) == nil)
        let done = MeaningFlag()
        let task = Task { () throws -> [[Float]] in
            let v = try await encoder.vectors(["Walks the dog at seven"])
            done.set()
            return v
        }
        // A check that something does NOT happen: no window is read while the turn runs.
        try await Task.sleep(for: .milliseconds(300))
        #expect(!done.isSet)
        hold.end()
        hold.end()  // a second end does nothing
        #expect(!gate.inTurn)
        #expect(try await task.value == [encoder.vector("Walks the dog at seven")])
        let inside = await gate.turn { gate.inTurn && gate.step({ _ in 1 }) == nil }
        #expect(inside && !gate.inTurn)
        do { _ = gate.beginTurn() }  // dropped without end(): it ends then
        #expect(!gate.inTurn)
    }

    @Test func aQueryWaitsForAScreeningThenReadsAnyway() async throws {
        let gate = ScreenFirstGate()
        let (encoder, _) = try tinyMeaning(gate: gate)
        #expect(try await encoder.query("Likes oat milk") == encoder.vector("Likes oat milk"))
        let hold = gate.beginTurn()
        let start = Date()
        let v = try await encoder.query("Likes oat milk", wait: .milliseconds(150))
        #expect(Date().timeIntervalSince(start) >= 0.14)  // it waited for the turn, then read
        #expect(v == encoder.vector("Likes oat milk"))
        hold.end()
    }

    /// An actor that asks a query, as the app's main actor or a turn's actor would.
    actor Caller {
        let encoder: MeaningEncoder
        init(_ encoder: MeaningEncoder) { self.encoder = encoder }
        func ask(wait: Duration) async throws -> [Float] { try await encoder.query("Likes oat milk", wait: wait) }
        func ping() -> Bool { true }
    }

    /// 68-6: a query never runs on, or sleeps on, its caller's actor. While one waits out a turn (300 ms), its caller
    /// answers at once. (A query run on its caller's executor with a blocking wait fails this; a main-actor test does
    /// not show it on Linux, where swift test's main actor is no single thread.)
    @Test func aQueryNeverHoldsItsCallersActor() async throws {
        let gate = ScreenFirstGate()
        let (encoder, _) = try tinyMeaning(gate: gate)
        let caller = Caller(encoder)
        let hold = gate.beginTurn()
        let asked = Task { try await caller.ask(wait: .milliseconds(300)) }
        try await Task.sleep(for: .milliseconds(30))
        let start = ContinuousClock.now
        _ = await caller.ping()
        let answeredIn = ContinuousClock.now - start
        hold.end()
        #expect(answeredIn < .milliseconds(150), "the caller's actor was held \(answeredIn)")
        #expect(try await asked.value == encoder.vector("Likes oat milk"))
        let again = gate.beginTurn()  // held first: the query waits, and is cancelled while it waits
        let cancelled = Task { try await caller.ask(wait: .seconds(5)) }
        try await Task.sleep(for: .milliseconds(20))
        cancelled.cancel()
        await #expect(throws: CancellationError.self) { try await cancelled.value }
        again.end()
    }

    @Test func aWindowGivesWayAtItsNextLayer() throws {
        let (encoder, fixture) = try tinyMeaning()
        let ids = encoder.windows(fixture.texts[5].text)[0]
        #expect(encoder.embed(ids, giveWay: { true }) == nil)
        var asked = 0
        #expect(encoder.embed(ids, giveWay: { asked += 1; return false }) == encoder.embed(ids))
        #expect(asked == 4 * encoder.layers.count)  // before each of a layer's four steps
    }
}

/// Bits of every array of the screen's model (its own layers and any routed or closer model's), to show meaning
/// work changes none.
func screenArrayBits(_ model: CrisisScreenModel) -> [UInt32] {
    var out: [UInt32] = []
    func add(_ a: [Float]) { out.append(UInt32(a.count)); out += a.map(\.bitPattern) }
    func one(_ m: CrisisScreenModel) {
        add(m.position); add(m.type0); add(m.lnW); add(m.lnB); add(m.headW); add(m.headB)
        add(m.word.scale); add(m.word.full); out += m.word.half.map { UInt32($0) }; out += m.word.q.map { UInt32(bitPattern: Int32($0)) }
        for l in m.layers {
            for lin in [l.qkv, l.out, l.ff1, l.ff2] {
                add(lin.w); add(lin.b); out.append(UInt32(lin.low.count))
                for low in lin.low { add(low.a); add(low.b) }
            }
            add(l.ln1W); add(l.ln1B); add(l.ln2W); add(l.ln2B)
        }
    }
    one(model)
    if let r = model.routed { one(r) }
    if let c = model.closer { one(c) }
    return out
}

/// The screen's verdict on each text, as bits (pCard and category), the turn before included for every other one.
func screenVerdictBits(_ model: CrisisScreenModel, _ texts: [String]) -> [UInt32] {
    texts.enumerated().flatMap { i, text -> [UInt32] in
        let v = i % 2 == 0 ? model.score(text) : model.score(text, previous: texts[i - 1])
        let p = model.read(text)
        return [v.pCard.bitPattern, v.category == .selfHarm ? 1 : 2] + p.map(\.bitPattern)
    }
}

/// crisis-reach's checks, on the made-up files (the real ones: MeaningRealFilesTests): the screen's verdicts are the
/// same to the bit with meaning work present and running beside it, its arrays are not changed, it gets no factors
/// (its layers' `low` stays empty), and the encoder reads the screen's arrays where they are (no copy).
/// Six lines, serialized: these run the encoder beside the screen in a debug build on core-mac, so they prove the
/// claim on the fewest lines (Compile 49059212581 stalled on the whole set). Every line of the set, and the real files:
/// MeaningRealFilesTests.theScreensVerdictsAreTheSameToTheBit (release, the real files, 222 texts).
@Suite("Meaning work leaves the crisis screen as it was", .serialized)
struct MeaningLeavesTheScreenTests {
    static let lines = 6
    @Test func theScreensArraysAndLayersAreUnchangedAndShared() async throws {
        let (encoder, fixture) = try tinyMeaning()
        let model = encoder.model
        let before = screenArrayBits(model)
        #expect(model.layers.allSatisfy { [$0.qkv, $0.out, $0.ff1, $0.ff2].allSatisfy { $0.low.isEmpty } })
        _ = try await encoder.vectors(Array(fixture.texts.map(\.text).prefix(Self.lines)))
        #expect(screenArrayBits(model) == before)
        #expect(model.layers.allSatisfy { [$0.qkv, $0.out, $0.ff1, $0.ff2].allSatisfy { $0.low.isEmpty } })
        #expect(encoder.layers.allSatisfy { [$0.qkv, $0.out, $0.ff1, $0.ff2].allSatisfy { !$0.low.isEmpty } })
        for (mine, screens) in zip(encoder.layers, model.layers) {
            for (a, b) in [(mine.qkv.w, screens.qkv.w), (mine.ff2.w, screens.ff2.w)] {
                let same = a.withUnsafeBufferPointer { pa in b.withUnsafeBufferPointer { pb in pa.baseAddress == pb.baseAddress } }
                #expect(same)
            }
        }
    }

    @Test func theScreensVerdictsAreTheSameToTheBitWithMeaningRunning() async throws {
        let fixture = try JSONDecoder().decode(MeaningFixture.self,
                                               from: Data(contentsOf: meaningFixtureURL("meaning/tiny_vectors", "json")))
        let screenURL = try meaningFixtureURL("crisis_screen/tiny", "bin")
        let texts = Array(fixture.texts.map(\.text).prefix(Self.lines))
        // Read with no meaning code built at all.
        let alone = try CrisisScreenModel.load(contentsOf: screenURL, expectedSHA256: fixture.screen_sha256)
        let expected = screenVerdictBits(alone, texts)
        // The same file, the encoder built on it and reading in the background while the screen reads.
        let gate = ScreenFirstGate()
        let (encoder, _) = try tinyMeaning(gate: gate)
        let running = Task { () throws -> Int in
            var rounds = 0
            while !Task.isCancelled { _ = try await encoder.vectors(texts, pause: .milliseconds(1)); rounds += 1; await Task.yield() }
            return rounds
        }
        let model = encoder.model
        let beside = try await OffPool.run { gate.screen { screenVerdictBits(model, texts) } }
        let ungated = try await OffPool.run { screenVerdictBits(model, texts) }
        running.cancel()
        _ = try? await running.value
        #expect(beside == expected)
        #expect(ungated == expected)
        #expect(screenVerdictBits(model, texts) == expected)
        // And through CrisisScreen, the object the app asks.
        let screen = CrisisScreen(model: model, clock: { Date(timeIntervalSince1970: 0) })
        let plain = CrisisScreen(model: alone, clock: { Date(timeIntervalSince1970: 0) })
        for text in texts { #expect(screen.care(for: text) == plain.care(for: text)) }
    }
}
