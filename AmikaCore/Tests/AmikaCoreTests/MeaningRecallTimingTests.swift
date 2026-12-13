import Foundation
import Testing
@testable import AmikaCore

private let timingEnvironment = ProcessInfo.processInfo.environment
#if DEBUG
private let timingDebug = true
#else
private let timingDebug = false
#endif
#if os(Linux)
private let timingPlatform = "linux"
#elseif os(macOS)
private let timingPlatform = "macos"
#else
private let timingPlatform = "apple"
#endif
private let timingFilesThere = timingEnvironment["CRISIS_SCREEN_FILE"] != nil && timingEnvironment["MEANING_FACTORS_FILE"] != nil

/// Why the timing suite did not run here, or nil when it runs. Its line says "not measured", so a run without the real
/// files (the Compile's core-mac job, for one) says so plainly and reports no number.
func meaningRecallTimingSkipped(debug: Bool, filesThere: Bool, platform: String) -> String? {
    var why: [String] = []
    if debug { why.append("a debug build") }
    if !filesThere { why.append("no real screen and factors files (CRISIS_SCREEN_FILE, MEANING_FACTORS_FILE)") }
    guard !why.isEmpty else { return nil }
    let place = platform == "linux" ? "Linux" : "Apple hardware"
    return "MEANING_RECALL_TIME not measured on \(place) (\(platform)): " + why.joined(separator: ", ")
}

@Suite("Meaning recall timing: says plainly when it is not measured")
struct MeaningRecallTimingSkippedTests {
    @Test func itSaysNotMeasuredWhenItCannotRun() {
        if let line = meaningRecallTimingSkipped(debug: timingDebug, filesThere: timingFilesThere, platform: timingPlatform) {
            print(line)
        }
        #expect(meaningRecallTimingSkipped(debug: false, filesThere: true, platform: "macos") == nil)
        #expect(meaningRecallTimingSkipped(debug: true, filesThere: true, platform: "macos")
                == "MEANING_RECALL_TIME not measured on Apple hardware (macos): a debug build")
        #expect(meaningRecallTimingSkipped(debug: false, filesThere: false, platform: "linux")?
                    .hasPrefix("MEANING_RECALL_TIME not measured on Linux (linux): no real screen") == true)
    }
}

/// Recall by meaning's costs on this machine (docs/MEANING.md, the wiring), with the real screen file and factors: a
/// measurement, not a unit test. Release builds only, real files only (never in git). Lines start MEANING_RECALL_TIME
/// and MEANING_RECALL_MEMORY. Without them, or in a debug build, `MeaningRecallTimingSkippedTests` prints
/// a "not measured" line instead. On the iPhone: not measured.
@Suite("Meaning recall: fill time, proposal time, memory (real files)",
       .enabled(if: !timingDebug && timingFilesThere),
       .serialized)
struct MeaningRecallTimingTests {
    static func residentBytes() -> Int {
        #if canImport(Darwin)
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return kr == KERN_SUCCESS ? Int(info.resident_size) : -1
        #else
        guard let statm = try? String(contentsOfFile: "/proc/self/statm", encoding: .utf8),
              let pages = statm.split(separator: " ").dropFirst().first.flatMap({ Int($0) }) else { return -1 }
        return pages * Int(sysconf(Int32(_SC_PAGESIZE)))
        #endif
    }

    static func ms(_ d: Duration) -> Double {
        Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15
    }

    static func percentile(_ values: [Double], _ p: Double) -> Double {
        let s = values.sorted()
        return s[min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))]
    }

    @Test func fillProposeAndMemory() async throws {
        let encoder = try MeaningRealFilesTests.encoder()
        let rows = meaningMadeUpRows(2000)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("meaning-recall-time-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let store = try MemoryStore(path: dir.appendingPathComponent("memory.db"))
        for (i, t) in rows.enumerated() { _ = try store.learn(key: "said:\(i)", kind: "said", text: t) }
        let texts = Array(Set(try store.facts().map(\.text))).sorted()

        // Fill: as the app runs it (batches of 8, utility priority, the gate free), saving to the store.
        let near = MeaningNear(encoder: encoder)
        var fills: [Double] = []
        for round in 0..<3 {
            near.forgetAll()
            let part = Array(texts[(round * 64)..<(round * 64 + 64)])
            let start = ContinuousClock.now
            try await near.fill(part, paused: { false }, save: { try? store.saveVectors($0) })
            fills.append(Self.ms(ContinuousClock.now - start) / 64)
        }
        near.forgetAll()
        try await near.fill(texts, paused: { false }, save: { try? store.saveVectors($0) })

        // Memory: 2000 rows' vectors read back from the store and seeded into a fresh ranker (what atLaunch keeps
        // resident), new arrays, so none shares storage with the fill's.
        let fresh = MeaningNear(encoder: encoder)
        let before = Self.residentBytes()
        fresh.seed(try store.factVectors())
        let after = Self.residentBytes()
        let seeded = texts.filter { fresh.vector($0) != nil }.count

        // Proposals over 2000 facts: the ask read now (not seeded), as in her turn; and the ranking alone (ask seeded).
        let asks = meaningMadeUpRows(2050).suffix(50).map { "Does " + $0.lowercased() + "?" }
        var whole: [Double] = [], ranking: [Double] = [], reads: [Double] = [], late = 0
        for ask in asks {
            let start = ContinuousClock.now
            let got = await MeaningRecall.proposals(for: ask, near: fresh, store: store, within: .milliseconds(60))
            let ms = Self.ms(ContinuousClock.now - start)
            whole.append(ms)
            if ms >= 60 { late += 1 }
            _ = got
            let read = ContinuousClock.now
            let vector = try await encoder.query(ask)
            reads.append(Self.ms(ContinuousClock.now - read))
            fresh.seed([ask: vector])
            let again = ContinuousClock.now
            _ = await MeaningRecall.proposals(for: ask, near: fresh, store: store, within: .milliseconds(60))
            ranking.append(Self.ms(ContinuousClock.now - again))
        }
        let f = String(format: "%.2f, %.2f, %.2f", fills[0], fills[1], fills[2])
        print(String(format: "MEANING_RECALL_TIME %@ release: the ask read alone (encoder.query, gate free): p50 %.2f ms, "
                     + "p95 %.2f ms, max %.2f ms over %d asks (the turn waits 60 ms)",
                     timingPlatform, Self.percentile(reads, 0.5), Self.percentile(reads, 0.95), reads.max() ?? 0, reads.count))
        print(String(format: "MEANING_RECALL_TIME %@ release: fill %@ ms a fact (3 runs of 64, batches of 8, gate free); "
                     + "proposals over %d facts, ask read now: p50 %.2f ms, p95 %.2f ms, max %.2f ms, %d of %d at or over 60 ms; "
                     + "ranking alone (ask read before): p50 %.2f ms, p95 %.2f ms",
                     timingPlatform, f, texts.count, Self.percentile(whole, 0.5), Self.percentile(whole, 0.95), whole.max() ?? 0, late, whole.count,
                     Self.percentile(ranking, 0.5), Self.percentile(ranking, 0.95)))
        print("MEANING_RECALL_MEMORY \(timingPlatform): \(seeded) vectors read from the store and seeded: resident +\((after - before) / 1024) KiB "
              + "(\(texts.count) x \(encoder.dimension) floats = \(texts.count * encoder.dimension * 4 / 1024) KiB of numbers)")
        #expect(whole.count == 50)
        #expect(reads.count == 50)
    }
}
