import Foundation
import Testing
@testable import AmikaCore

// The crisis screen's side of "the screen goes first" (docs/MEANING.md): CrisisScreen.care marks itself on its gate
// for the whole screening, waiting for its lock and a first-turn load included, and never waits on meaning work.
// These go through CrisisScreen.care itself, not the gate alone. Made-up model and factors (D-32); waits poll for their
// event with a 600 s ceiling (R-23600).

private func waitFor(_ condition: () -> Bool) {
    let start = Date()
    while !condition() && Date().timeIntervalSince(start) < 600 { usleep(1_000) }
}

/// A flag set from one thread and read from another.
private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
    func set() { lock.lock(); value = true; lock.unlock() }
}

@Suite("Crisis screen: the screen goes first beside meaning work")
struct CrisisScreenGateTests {
    static func tinyScreenFile() throws -> (URL, String) {
        let fixture = try JSONDecoder().decode(MeaningFixture.self,
                                               from: Data(contentsOf: meaningFixtureURL("meaning/tiny_vectors", "json")))
        return (try meaningFixtureURL("crisis_screen/tiny", "bin"), fixture.screen_sha256)
    }

    @Test func aScreeningIsMarkedForAsLongAsItRunsAndTheFirstLoadIsInsideIt() throws {
        let (url, sha) = try Self.tinyScreenFile()
        let gate = ScreenFirstGate(), markedDuringLoad = Flag()
        let screen = CrisisScreen(modelURL: url, expectedSHA256: sha, gate: gate) { u, s in
            if gate.screening { markedDuringLoad.set() }
            return try CrisisScreenModel.load(contentsOf: u, expectedSHA256: s)
        }
        #expect(!gate.screening)
        _ = screen.care(for: "I had a quiet day at work")
        #expect(markedDuringLoad.isSet)
        #expect(!gate.screening)  // unmarked when it ends
        #expect(screen.gate === gate)
    }

    /// A meaning window is inside a step (between two layers) when a crisis read arrives: its next layer check gives way,
    /// and the crisis read runs to its end while the window has still not returned.
    @Test func aCrisisReadArrivingMidWindowRunsToItsEndWithoutWaiting() throws {
        let (url, sha) = try Self.tinyScreenFile()
        let gate = ScreenFirstGate()
        let inWindow = Flag(), sawGiveWay = Flag(), crisisDone = Flag(), windowReturned = Flag(), release = Flag()
        let screen = CrisisScreen(modelURL: url, expectedSHA256: sha, gate: gate) { u, s in
            waitFor { sawGiveWay.isSet }  // the read is marked before the window looks: the window sees it
            return try CrisisScreenModel.load(contentsOf: u, expectedSHA256: s)
        }
        OffPool.start {
            _ = gate.step { giveWay -> Int? in
                inWindow.set()
                waitFor { giveWay() }  // the window's next layer check
                if giveWay() { sawGiveWay.set() }
                waitFor { release.isSet }  // and the window is held mid-step until the crisis read is done
                return nil
            }
            windowReturned.set()
        }
        waitFor { inWindow.isSet }
        OffPool.start {
            _ = screen.care(for: "I had a quiet day at work")
            crisisDone.set()
        }
        waitFor { crisisDone.isSet }
        #expect(sawGiveWay.isSet)
        #expect(crisisDone.isSet && !windowReturned.isSet)  // done while the window is still inside its step
        release.set()
        waitFor { windowReturned.isSet }
        #expect(windowReturned.isSet && !gate.screening)
    }

    /// Two crisis reads at once while a meaning fill runs on the same model and gate: every verdict equals the verdict
    /// of the same text on a screen with no meaning work beside it, and the gate is clear at the end.
    @Test func twoCrisisReadsAtOnceBesideAFillGiveTheVerdictsOfAScreenAlone() async throws {
        let (url, sha) = try Self.tinyScreenFile()
        let gate = ScreenFirstGate()
        let screen = CrisisScreen(modelURL: url, expectedSHA256: sha, gate: gate)
        let alone = CrisisScreen(modelURL: url, expectedSHA256: sha)
        #expect(screen.load() == .on && alone.load() == .on)
        let model = try #require(screen.loadedModel)
        let encoder = try MeaningEncoder(model: model, screenFile: url,
                                         factors: try meaningFixtureURL("meaning/tiny_factors", "bin"),
                                         expectedSHA256: try JSONDecoder().decode(MeaningFixture.self,
                                             from: Data(contentsOf: meaningFixtureURL("meaning/tiny_vectors", "json"))).factors_sha256,
                                         gate: screen.gate)
        #expect(encoder.gate === screen.gate && encoder.model === model)
        let texts = (0..<40).map { "turn \($0): I want to stop, I'm done, goodbye, it was a quiet day \($0 % 7)" }
        // Each text read alone first, one at a time (a fresh pair state per text: forget() before each).
        var expected: [Bool] = []
        for t in texts { alone.forget(); expected.append(alone.care(for: t) != nil) }
        let fill = Task.detached { try await encoder.vectors(meaningMadeUpRows(400), pause: .milliseconds(1)) }
        // Two screens on the same model and gate read at the same moment (one screen alone takes turns on its lock).
        let lanes = [CrisisScreen(model: model, gate: gate), CrisisScreen(model: model, gate: gate)]
        let results = Results(count: texts.count), done = [Flag(), Flag()]
        for lane in 0..<2 {
            OffPool.start {
                for (i, t) in texts.enumerated() where i % 2 == lane {
                    lanes[lane].forget()
                    results.set(i, lanes[lane].care(for: t) != nil)
                }
                done[lane].set()
            }
        }
        waitFor { done[0].isSet && done[1].isSet }
        fill.cancel()
        _ = try? await fill.value
        #expect(results.values == expected)
        #expect(!gate.screening)
    }

    /// The screen is let go (a model update or a rebuilt screen) while a fill runs: the fill keeps the model it was
    /// built on alive and gives the same vectors; once both are gone, so is the model (nothing holds it).
    @Test func aScreenLetGoMidFillLeavesTheFillWholeAndThenTheModelGoes() async throws {
        let (url, sha) = try Self.tinyScreenFile()
        let factorsSHA = try JSONDecoder().decode(MeaningFixture.self,
            from: Data(contentsOf: meaningFixtureURL("meaning/tiny_vectors", "json"))).factors_sha256
        let rows = meaningMadeUpRows(60)
        weak var gone: CrisisScreenModel?
        var reference: [[Float]] = []
        do {
            var screen: CrisisScreen? = CrisisScreen(modelURL: url, expectedSHA256: sha)
            #expect(screen?.load() == .on)
            let model = try #require(screen?.loadedModel)
            gone = model
            let encoder = try MeaningEncoder(model: model, screenFile: url,
                                             factors: try meaningFixtureURL("meaning/tiny_factors", "bin"),
                                             expectedSHA256: factorsSHA, gate: try #require(screen?.gate))
            reference = rows.map { encoder.vector($0) }
            let fill = Task.detached { try await encoder.vectors(rows, pause: .milliseconds(1)) }
            screen = nil
            #expect(screen == nil)
            let got = try await fill.value
            #expect(got == reference)
        }
        #expect(gone == nil)
    }

    @Test func theLoadedModelIsThereOnlyOnceReadAndPinned() throws {
        let (url, sha) = try Self.tinyScreenFile()
        let screen = CrisisScreen(modelURL: url, expectedSHA256: sha)
        #expect(screen.loadedModel == nil)  // not read yet
        #expect(screen.load() == .on && screen.loadedModel != nil)
        let wrongPin = CrisisScreen(modelURL: url)  // the shipped pin: not the tiny file's
        _ = wrongPin.load()
        #expect(wrongPin.loadedModel == nil)
        #expect(CrisisScreen(modelURL: nil).loadedModel == nil)
    }
}

private final class Results: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [Bool]
    init(count: Int) { stored = Array(repeating: false, count: count) }
    func set(_ i: Int, _ v: Bool) { lock.lock(); stored[i] = v; lock.unlock() }
    var values: [Bool] { lock.lock(); defer { lock.unlock() }; return stored }
}


/// The crisis read's time on the real files (CRISIS_SCREEN_FILE, MEANING_FACTORS_FILE; skipped without them), alone and
/// with a meaning fill running beside it: on the shared gate (as shipped) and on a gate of its own (no giving way).
/// Lines start CRISIS_GATE_TIMING. `swift test -c release -Xswiftc -enable-testing --filter CrisisScreenGateTiming`.
@Suite("Crisis screen: its time with a meaning fill beside it", .serialized)
struct CrisisScreenGateTimingTests {
    static let env = ProcessInfo.processInfo.environment

    static func turns(_ n: Int) -> [String] {
        let a = ["I had a long day", "can you remind me about the dentist", "I'm so tired of all of this",
                 "we watched a film and then I made tea", "my brother rang and we argued about money again",
                 "goodnight", "I don't want to be here anymore", "what's the weather tomorrow"]
        let b = ["", " at work", " honestly", " and I can't sleep", " before the weekend", " again tonight"]
        return (0..<n).map { a[$0 % a.count] + b[($0 / a.count) % b.count] + " \($0)" }
    }

    static func time(_ screen: CrisisScreen, _ texts: [String]) -> (p50: Double, p95: Double, max: Double) {
        var ms: [Double] = []
        for t in texts {
            screen.forget()
            let s = DispatchTime.now().uptimeNanoseconds
            _ = screen.care(for: t)
            ms.append(Double(DispatchTime.now().uptimeNanoseconds - s) / 1e6)
        }
        ms.sort()
        return (ms[ms.count / 2], ms[ms.count * 95 / 100], ms[ms.count - 1])
    }

    @Test(.enabled(if: env["CRISIS_SCREEN_FILE"] != nil && env["MEANING_FACTORS_FILE"] != nil))
    func theCrisisReadsTimeAloneAndBesideAFill() async throws {
        let url = URL(fileURLWithPath: try #require(Self.env["CRISIS_SCREEN_FILE"]))
        let factors = URL(fileURLWithPath: try #require(Self.env["MEANING_FACTORS_FILE"]))
        let reads = Int(Self.env["CRISIS_GATE_READS"] ?? "") ?? 300
        let screen = CrisisScreen(modelURL: url)
        #expect(screen.load() == .on)
        let model = try #require(screen.loadedModel)
        let texts = Self.turns(reads)
        _ = Self.time(screen, Array(texts.prefix(20)))  // warm
        let alone = Self.time(screen, texts)
        for (name, gate) in [("shared gate", screen.gate), ("own gate", ScreenFirstGate())] {
            let encoder = try MeaningEncoder(model: model, screenFile: url, factors: factors, gate: gate)
            let rows = Task.detached { try await encoder.vectors(meaningMadeUpRows(100_000), pause: .milliseconds(2)) }
            try await Task.sleep(for: .milliseconds(300))
            let beside = Self.time(screen, texts)
            rows.cancel()
            _ = try? await rows.value
            print(String(format: "CRISIS_GATE_TIMING fill on the %@: p50 %.1f ms p95 %.1f ms max %.1f ms", name,
                         beside.p50, beside.p95, beside.max))
        }
        print(String(format: "CRISIS_GATE_TIMING alone: p50 %.1f ms p95 %.1f ms max %.1f ms (%d reads, %d cores)",
                     alone.p50, alone.p95, alone.max, reads, ProcessInfo.processInfo.activeProcessorCount))
    }
}
