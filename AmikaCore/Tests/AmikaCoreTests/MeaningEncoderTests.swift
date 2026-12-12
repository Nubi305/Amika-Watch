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
        let plain = MeaningEncoder(unadapted: encoder.model)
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
            try MeaningEncoder(model: model, screenFile: screen, factors: factors)
        }
        let nowhere = FileManager.default.temporaryDirectory.appendingPathComponent("no-such-meaning-\(UUID()).bin")
        #expect(throws: MeaningEncoder.LoadError.missing) {
            try MeaningEncoder(model: model, screenFile: screen, factors: nowhere, expectedSHA256: fixture.factors_sha256)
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
        #expect(gate.step({ 1 }) == nil)
        release.signal()
        let got = try await task.value
        #expect(done.isSet && got == ["My sister lives in Leeds", "Hates coriander"].map { encoder.vector($0) })
        #expect(!gate.screening && gate.step({ 1 }) == 1)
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

    @Test func aScreeningWaitsOnlyForTheStepAlreadyRunning() async throws {
        let gate = ScreenFirstGate()
        let inStep = DispatchSemaphore(value: 0), finishStep = DispatchSemaphore(value: 0)
        let stepped = MeaningFlag(), screened = MeaningFlag()
        OffPool.start { _ = gate.step { inStep.signal(); finishStep.wait(); stepped.set() } }
        try await OffPool.run { inStep.wait() }
        OffPool.start { gate.screen { screened.set() } }
        var start = Date()
        while !gate.screening && Date().timeIntervalSince(start) < 600 { try await Task.sleep(for: .milliseconds(5)) }
        // The screening is marked: no new step starts, and it runs as soon as the running one ends.
        #expect(gate.step({ 1 }) == nil)
        #expect(!screened.isSet)
        finishStep.signal()
        start = Date()
        while !screened.isSet && Date().timeIntervalSince(start) < 600 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(stepped.isSet && screened.isSet)
    }
}
