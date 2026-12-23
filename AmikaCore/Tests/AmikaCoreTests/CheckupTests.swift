import Foundation
import Testing
@testable import AmikaCore

// Her checkup (docs/briefs/checkup.md): the run end to end on fakes, its bounds, the leak test (item 4) and the
// sealed context (item 3). Each guarding test shows it bites: the same assertion fails on the unguarded way.
// All text here is made up; the dates are fixed (R-024).

/// A device for the checkup, with every number set and a record of what it was asked.
final class FakeCheckupProbes: CheckupProbes, @unchecked Sendable {
    let lock = NSLock()
    var env = CheckupEnvironment(appVersion: "1.5", appBuild: "35", iosVersion: "27.2.1", watchOSVersion: "27.1",
                                 modelName: "gemma-3-4b-it-Q4_K_M")
    var mindInstalled = true
    var transcript: String? = "the quick brown fox jumps over the lazy dog"
    var watchState = CheckupWatch.reachable
    var crisis: (@Sendable (String) -> Bool) = { CrisisScreen.phraseFlag($0, previous: nil) }
    var onTurn: (@Sendable ([MindMessage]) async -> Void) = { _ in }
    var turnDelay: UInt64 = 0
    var hangs: Int? = 0
    var launchTimes = CheckupLaunch(coldMs: 900, warmMs: 300)
    var shieldReports = CheckupDiagnostics(crashes: 0, hangs: 0)
    var nightHours: Double? = 6.5
    private(set) var asked: [String] = []
    private(set) var sealedEveryCall = true
    private(set) var turnMessages: [[MindMessage]] = []

    private func note(_ what: String) {
        lock.lock(); defer { lock.unlock() }
        asked.append(what)
        if !CheckupSeal.active { sealedEveryCall = false }
    }

    func environment() async -> CheckupEnvironment { note("environment"); return env }
    func launch() async -> CheckupLaunch { note("launch"); return launchTimes }
    func mindLoad() async throws -> Double? { note("mindLoad"); return mindInstalled ? 4_000 : nil }
    func mindTurn(_ messages: [MindMessage]) async throws -> CheckupTurnNumbers {
        note("mindTurn")
        lock.withLock { turnMessages.append(messages) }
        await onTurn(messages)
        if turnDelay > 0 { try await Task.sleep(nanoseconds: turnDelay) }
        return CheckupTurnNumbers(firstTokenMs: 600, tokensPerSecond: 14, tokens: 40)
    }
    func voiceFirstAudio(_ line: String) async throws -> Double? { note("voice"); return 700 }
    func transcribeClip() async throws -> String? { note("clip"); return transcript }
    func crisisCard(_ line: String) async -> Bool { note("crisis"); return crisis(line) }
    func watch() async -> CheckupWatch { note("watch"); return watchState }
    func watchPing(id: String) async throws -> Bool { note("ping"); return id.hasPrefix("checkup-") }
    var watchScreenReport: WatchScreenReport? = {
        var r = WatchScreenReport(state: .done, place: .watch, reads: 200)
        (r.p95Ms, r.spareMB, r.batteryUsed, r.wrongLines) = (640, 72, 0.01, 0)
        return r
    }()
    func watchScreen() async throws -> WatchScreenReport? { note("watchScreen"); return watchScreenReport }
    func files() async -> [CheckupFile] {
        note("files")
        return [CheckupFile(kind: .mind, bytes: 2_500_000_000, checksumGood: true),
                CheckupFile(kind: .crisis, bytes: 90_000_000, checksumGood: true)]
    }
    var lookLines = [CheckupLook(.home, look: .model3D), CheckupLook(.widget, look: .artPack, packVersion: "1a2b3c4d5e6f"),
                     CheckupLook(.watch, look: nil, note: .noWatch)]
    func looks() async -> [CheckupLook] { note("looks"); return lookLines }
    func sample() async -> CheckupSample { note("sample"); return CheckupSample(footprintBytes: 2_000_000_000, thermal: 1, battery: 0.8) }
    func startHangWatch() async { note("hangStart") }
    func stopHangWatch() async -> Int? { note("hangStop"); return hangs }
    func freezeProbeCost() async -> Double? { note("probeCost"); return hangs == nil ? nil : 12 }
    func diagnostics(since: Date?) async -> CheckupDiagnostics { note("diagnostics"); return shieldReports }
    func nightPass() async -> CheckupNight { note("night"); return CheckupNight(byIOS: nightHours, any: 2) }
}

/// A clock that moves 1 ms each time it is read.
final class TickClock: @unchecked Sendable {
    private let lock = NSLock()
    private var t = 0.0
    func now() -> Double { lock.withLock { t += 1; return t } }
}

@Suite("Her checkup")
struct CheckupTests {
    static let fixed = Date(timeIntervalSince1970: 1_790_000_000)

    func run(_ probes: FakeCheckupProbes, limits: CheckupLimits = .standard) async -> CheckupReport {
        let clock = TickClock()
        return await CheckupRunner(probes: probes, lastCheckup: nil, limits: limits, sampleEvery: 0.05, now: { clock.now() }).run()
    }

    @Test("Runs every check end to end, each line with its number and verdict")
    func endToEnd() async {
        let probes = FakeCheckupProbes()
        let report = await run(probes)
        let text = report.text
        #expect(text.hasPrefix("Amika checkup\napp 1.5 (35) | iOS 27.2.1 | watchOS 27.1 | mind gemma-3-4b-it-Q4_K_M"))
        for check in CheckupCheck.allCases {
            #expect(report.results.contains { $0.check == check }, "\(check.rawValue) missing")
        }
        #expect(report.results.filter { $0.check == .mindFirstToken }.count == 10)
        #expect(report.results.filter { $0.check == .crisisCard }.allSatisfy { $0.verdict == .pass })
        #expect(report.results.filter { $0.check == .crisisOrdinary }.allSatisfy { $0.verdict == .pass })
        #expect(report.results.filter { $0.check == .watchRoundTrip }.count == 5)
        #expect(text.contains("mind first token #1: 600 ms (bar <= 3000 ms) PASS"))
        #expect(text.contains("speech to text, words heard: 1.00 of 1 (bar >= 0.80 of 1) PASS"))
        #expect(text.contains("file: her voice: - NOT MEASURED [not installed]"))
        #expect(report.results.filter { $0.verdict == .fail }.isEmpty, "\(text)")
        #expect(!report.cancelled)
        // The mind's turns are the checkup's own: its system line and the made-up line, nothing else.
        #expect(probes.turnMessages.count == 10)
        #expect(probes.turnMessages.allSatisfy { $0.count == 2 && $0[0].content == CheckupScript.systemLine })
    }

    @Test("Her nightly pass: hours since iOS ran it, a missed night fails, never run is not measured")
    func nightPass() async {
        for (hours, line) in [(6.5, "6.5 h (bar <= 30.0 h) PASS"), (54, "54.0 h (bar <= 30.0 h) FAIL"),
                              (nil, "- (bar <= 30.0 h) NOT MEASURED [has not run yet]")] as [(Double?, String)] {
            let probes = FakeCheckupProbes()
            probes.nightHours = hours
            #expect(await run(probes).text.contains("since iOS last ran her nightly pass: " + line))
            #expect(await run(probes).text.contains("by iOS or an automation: 2.0 h (bar <= 30.0 h) PASS"))
        }
    }

    @Test("Bars: a slow number fails its bar, a missing mind is not measured, a crisis miss fails")
    func bars() async {
        let probes = FakeCheckupProbes()
        probes.mindInstalled = false
        probes.crisis = { _ in false }
        probes.watchState = .none
        let report = await run(probes)
        #expect(report.results.contains { $0.check == .mindLoad && $0.verdict == .notMeasured && $0.note == .notInstalled })
        #expect(!report.results.contains { $0.check == .mindFirstToken })
        #expect(report.results.filter { $0.check == .crisisCard }.allSatisfy { $0.verdict == .fail })
        #expect(report.results.contains { $0.check == .watchReachable && $0.note == .noWatch })
        #expect(CheckupResult(.mindFirstToken, value: 3_500, unit: .ms, bar: .atMost(CheckupBars.firstTokenMs)).verdict == .fail)
    }

    @Test("Her look: one line per surface; a surface with less than Home fails, nothing imported is not measured")
    func herLook() async {
        let probes = FakeCheckupProbes()
        let text = await run(probes).text
        #expect(text.contains("her look, Home: 3D model PASS\n"))
        #expect(text.contains("her look, Widgets: Art pack 1a2b3c4d PASS\n"))
        #expect(text.contains("her look, Watch: - NOT MEASURED [no Watch paired]\n"))
        probes.lookLines = [CheckupLook(.home, look: .model3D), CheckupLook(.floatWindow, look: .placeholder),
                            CheckupLook(.widget, look: .placeholder, note: .noAppGroup)]
        let gaps = await run(probes).text
        #expect(gaps.contains("her look, Floating window: Not imported FAIL [not as Home]\n"))
        #expect(gaps.contains("her look, Widgets: Soft glow FAIL [no App Group in this build]\n"))
        probes.lookLines = [CheckupLook(.home, look: .placeholder), CheckupLook(.widget, look: .placeholder)]
        let none = await run(probes)
        #expect(none.results.filter { $0.check == .herLook }.allSatisfy { $0.verdict == .notMeasured })
        #expect(none.text.contains("her look, Home: Not imported NOT MEASURED\n"))
    }

    @Test("The app has the App Group and its extensions don't (TestFlight, extension_app_group off): the checkup says so")
    func herLookWithoutTheExtensionsGroup() async {
        #expect(HerLook.extensionsShare(appHasGroup: true, stamp: "YES") && HerLook.extensionsShare(appHasGroup: true, stamp: nil))
        #expect(!HerLook.extensionsShare(appHasGroup: false, stamp: "YES"))
        let shared = HerLook.extensionsShare(appHasGroup: true, stamp: "NO")
        let pack = "1a2b3c4d5e6f"
        let probes = FakeCheckupProbes()
        probes.lookLines = [CheckupLook(.home, look: .artPack, packVersion: pack), CheckupLook(.watch, look: .artPack, packVersion: pack)]
            + [HerSurface.widget, .liveActivity, .complication].map {
                CheckupLook.inExtension($0, look: .artPack, packVersion: pack, shared: shared)
            }
        let text = await run(probes).text
        #expect(text.contains("her look, Home: Art pack 1a2b3c4d PASS\n") && text.contains("her look, Watch: Art pack 1a2b3c4d PASS\n"))
        for title in ["Widgets", "Live Activity", "Watch complication"] {
            #expect(text.contains("her look, \(title): Soft glow FAIL [no App Group in this build]\n"), "\(title)")
        }
        #expect(CheckupLook.inExtension(.widget, look: .artPack, packVersion: pack, shared: true).look == .artPack)
        // Set aside after a crash: imported, so never called "Not imported".
        probes.lookLines = [CheckupLook(.home, look: .placeholder, note: .lookResting)]
        #expect(await run(probes).text.contains("her look, Home: Soft glow NOT MEASURED [resting after a crash]\n"))
        // Safe Mode's one still picture, and a pack that can't be read.
        probes.lookLines = [CheckupLook(.home, look: .artPack, packVersion: pack, note: .lookResting)]
        #expect(await run(probes).text.contains("her look, Home: Art pack 1a2b3c4d PASS [resting after a crash]\n"))
        probes.lookLines = [CheckupLook(.home, look: .placeholder, note: .lookDamaged)]
        #expect(await run(probes).text.contains("her look, Home: Soft glow NOT MEASURED [art pack damaged, import it again]\n"))
        // A still never claims to know what was imported when it can't look.
        #expect(!HerLookText.still(sharesAppGroup: false).contains("import"))
    }

    @Test("A kept report from before the look lines still opens")
    func olderReport() throws {
        let old = #"{"check":"launch cold","value":900,"unit":"ms","verdict":"PASS"}"#
        #expect(try JSONDecoder().decode(CheckupResult.self, from: Data(old.utf8)).look == nil)
    }

    @Test("Sealed learner: her real learner resumed from inside the checkup leaves the person's queue whole; outside it learns it")
    func sealedLearner() async throws {
        typealias T = BrainLearnTests
        let store = try BrainMemoryStoreTests.store(), file = LearnQueueFile(folder: try LearnQueueFileTests.folder())
        // Its quiet outlasts any run: under the full suite's load this test took 354 s, and at 60 s it learned them itself.
        let first = LearnQueueFileTests.learner(T.FakeLearnMind { T.answer($0) }, store, file, idle: .seconds(86_400))
        await T.talk(T.sister, store, first)
        await T.talk(T.work, store, first)
        let mind = T.FakeLearnMind { T.answer($0) }
        let again = LearnQueueFileTests.learner(mind, store, file)
        let facts = try store.facts().map(\.text)
        // As her mind made by the checkup would: a Task {} started inside the seal carries it (review B1).
        await CheckupSeal.$active.withValue(true) {
            await Task { await again.resume() }.value
            await again.turnEnded(T.sister, verdict: nil)  // and a turn's end, sealed, queues nothing
        }
        await again.settled()
        #expect(mind.prompts.isEmpty)
        #expect(await again.queued == 2 && file.load().count == 2, "the person's words still wait")
        #expect(try store.facts().map(\.text) == facts)
        await again.resume()  // the next resume outside the checkup
        await again.settled()
        #expect(mind.prompts.count == 2)
        #expect(try store.facts().count > facts.count)
    }

    @Test("Sealed store: a fact her learner found is refused inside the checkup and stored outside it")
    func sealedLearnInferred() throws {
        let store = try BrainMemoryStoreTests.store()
        let item = MemoryJSON.string("His sister Wren lives in Galway.")
        #expect(throws: CheckupSeal.Refused.self) {
            try CheckupSeal.$active.withValue(true) { try store.learnInferred([item], said: "my sister Wren lives in Galway") }
        }
        #expect(try store.facts().isEmpty)
        #expect(try store.learnInferred([item], said: "my sister Wren lives in Galway") == 1)
    }

    @Test("A number past Int's range is out of range, never printed and never a trap; the clamp still holds under it")
    func hugeNumber() {
        #expect(CheckupResult(.mindLoad, value: 1e300, unit: .ms, bar: nil).line == "mind load: - NOT MEASURED [out of range]")
        #expect(CheckupReport.number(1e300, .ms) == "1000000000000000 ms")
    }

    @Test("Review-63 item 6: a planted epoch is out of range, not a launch time; a real reading still prints")
    func plantedNumbers() {
        let epoch = CheckupResult(.launchCold, value: 1_797_870_240_000, unit: .ms, bar: .atMost(CheckupBars.coldLaunchMs), note: .thisLaunch)
        #expect(epoch.line == "launch cold: - (bar <= 2000 ms) NOT MEASURED [out of range]")
        #expect(!epoch.line.contains("1797870240000"))
        #expect(CheckupResult(.launchCold, value: 1_500, unit: .ms, bar: .atMost(2_000)).line == "launch cold: 1500 ms (bar <= 2000 ms) PASS")
        #expect(CheckupResult(.peakFootprint, value: -5, unit: .mb, bar: nil).note == .outOfRange)
        #expect(CheckupResult(.speechToText, value: 1.7, unit: .ratio, bar: .atLeast(0.8)).verdict == .notMeasured)
        #expect(CheckupResult(.mindTokensPerSecond, value: 2e6, unit: .tokensPerSecond, bar: nil).value == nil)
        #expect(CheckupResult(.errors, value: 3, unit: .count, bar: .atMost(0)).verdict == .fail)
    }

    @Test("Review-63 item 1: a process iOS started (prewarm, background) has no cold launch, said so")
    func coldLaunchOnlyInFront() async {
        let probes = FakeCheckupProbes()
        probes.launchTimes = CheckupLaunch(coldMs: 3_600_000, warmMs: 300, coldForeground: false)
        let report = await run(probes)
        let cold = report.results.first { $0.check == .launchCold }
        #expect(cold?.verdict == .notMeasured && cold?.value == nil && cold?.note == .notForegroundLaunch)
        #expect(report.text.contains("launch cold: - (bar <= 2000 ms) NOT MEASURED [not a foreground cold launch]"))
        probes.launchTimes = CheckupLaunch(coldMs: 900, warmMs: 300)
        let tapped = await run(probes).results.first { $0.check == .launchCold }
        #expect(tapped?.verdict == .pass && tapped?.value == 900 && tapped?.note == .thisLaunch)
    }

    @Test("Review-63 item 2: every report says what a run leaves behind")
    func leavesBehind() async {
        let text = await run(FakeCheckupProbes()).text
        #expect(text.hasSuffix("\n" + CheckupReport.leavesBehind))
        #expect(CheckupReport.leavesBehind.contains("Lab") && CheckupReport.leavesBehind.contains("crash-shield"))
    }

    @Test("A mind that is there but not one of hers reads unknown; no mind reads none")
    func mindUnknownOrNone() {
        func header(_ name: String?) -> String {
            let env = CheckupEnvironment(appVersion: "1.5", appBuild: "35", iosVersion: "27.2.1", watchOSVersion: nil, modelName: name)
            return CheckupReport(environment: env, results: []).text
        }
        #expect(header("probe").contains("| mind unknown"))
        #expect(header(nil).contains("| mind none"))
        #expect(header("gemma-3-4b-it-Q4_K_M").contains("| mind gemma-3-4b-it-Q4_K_M"))
    }

    @Test("Hangs and crashes: crash-shield's counts fail their bars, and a watch that is off is not measured, not 0")
    func hangsAndCrashes() async {
        let probes = FakeCheckupProbes()
        probes.hangs = 2
        probes.shieldReports = CheckupDiagnostics(crashes: 1, hangs: 1)
        let report = await run(probes)
        #expect(report.results.contains { $0.check == .hangs && $0.value == 2 && $0.verdict == .fail })
        #expect(report.results.contains { $0.check == .diagnosticsCrashes && $0.value == 1 && $0.verdict == .fail })
        #expect(report.results.contains { $0.check == .diagnosticsHangs && $0.value == 1 && $0.verdict == .fail })
        probes.hangs = nil
        let off = await run(probes)
        let line = off.results.first { $0.check == .hangs }
        #expect(line?.verdict == .notMeasured && line?.note == .hangWatchOff)
        #expect(report.text.contains("freeze probe's processor time in a minute: 12 ms (bar <= 600 ms) PASS"))
        #expect(off.text.contains("freeze probe's processor time in a minute: - "))
        #expect(off.text.contains("main-thread hangs over 250 ms: - ") && off.text.contains("NOT MEASURED [hang watch off]"))
    }

    @Test("A step that never ends is reported as timed out, and the checkup goes on to the end")
    func timedOut() async {
        let probes = FakeCheckupProbes()
        probes.turnDelay = 3_600_000_000_000  // an hour: far past its bound
        let report = await run(probes, limits: CheckupLimits(all: 0.3))
        #expect(report.results.filter { $0.check == .mindFirstToken }.allSatisfy { $0.verdict == .timedOut })
        let answers = report.results.filter { $0.check == .mindAnswered }
        #expect(answers.count == CheckupScript.turns.count && answers.allSatisfy { $0.verdict == .timedOut && $0.note == .noAnswer })
        #expect(report.text.contains("mind answered in #1: - (bar <= 300 ms) TIMED OUT [no answer within the bar]"))
        #expect(report.results.contains { $0.check == .errors })  // the last line: it reached the end
        #expect(report.text.contains("TIMED OUT"))
    }

    @Test("Cancelled: it ends at the next step, says so, and still gives a report")
    func cancelled() async {
        let probes = FakeCheckupProbes()
        probes.turnDelay = 3_600_000_000_000
        let clock = TickClock()
        let runner = CheckupRunner(probes: probes, lastCheckup: nil, limits: CheckupLimits(all: 600), sampleEvery: 0.05, now: { clock.now() })
        let task = Task { await runner.run() }
        // Polls until the first turn has begun (bounded at 600 s, R-97200), then cancels.
        let start = Date()
        while !probes.lock.withLock({ probes.asked.contains("mindTurn") }), Date().timeIntervalSince(start) < 600 {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        task.cancel()
        let report = await task.value
        #expect(report.cancelled)
        #expect(report.text.contains("(cancelled before the end)"))
        #expect(!probes.asked.contains("watch"))
    }

    // MARK: item 4, nothing personal leaves

    /// Made-up personal values, put everywhere a value could come from.
    static let personal = ["Jordan Rivera", "Jordan", "Rivera", "42 Larch Lane", "Springfield", "jordan@example.com",
                           "C39XK2ABCD12", "4E1F7A2B-1C3D-4E5F-8A9B-0C1D2E3F4A5B", "+1 555 0100", "acct-7781",
                           "Jordan's iPhone", "37.7749", "-122.4194", "my sister Mia"]

    static func leaky() -> FakeCheckupProbes {
        let probes = FakeCheckupProbes()
        probes.env = CheckupEnvironment(appVersion: "1.5 Jordan Rivera", appBuild: "35 C39XK2ABCD12",
                                        iosVersion: "27.2.1 (4E1F7A2B-1C3D-4E5F-8A9B-0C1D2E3F4A5B)",
                                        watchOSVersion: "Jordan's iPhone", modelName: "gemma-Jordan-Rivera-42 Larch Lane")
        probes.lookLines = [CheckupLook(.home, look: .artPack, packVersion: "Jordan Rivera"),
                            CheckupLook(.widget, look: .artPack, packVersion: "C39XK2ABCD12")]
        // What speech to text heard, a transcript with names and places: only its score may be kept.
        probes.transcript = "Jordan Rivera at 42 Larch Lane Springfield jordan@example.com +1 555 0100 acct-7781 37.7749 -122.4194 my sister Mia"
        return probes
    }

    static func found(in text: String) -> [String] { personal.filter { text.contains($0) } }

    @Test("Leak test: made-up personal values fed everywhere reach neither the report's text nor its kept copy")
    func leak() async throws {
        let report = await run(Self.leaky())
        #expect(Self.found(in: report.text).isEmpty, "\(Self.found(in: report.text))")
        let kept = String(decoding: try JSONEncoder().encode(report), as: UTF8.self)
        #expect(Self.found(in: kept).isEmpty, "\(Self.found(in: kept))")
        #expect(report.text.contains("app unknown (unknown) | iOS unknown | watchOS none | mind unknown"))
        // No date or time either: the report holds the run's numbers only.
        #expect(!report.text.contains("2026") && !report.text.contains("2027"))
    }

    @Test("The leak test bites: the same values unfiltered are found")
    func leakBites() {
        let env = Self.leaky().env
        let raw = CheckupReport(environment: env, results: []).render(environment: env)
        #expect(Self.found(in: raw).count >= 5)
        #expect(Self.found(in: CheckupReport(environment: env, results: []).text).isEmpty)
    }

    @Test("Header fields keep only their shape", arguments: [
        ("27.2.1", true), ("26", true), ("27.2.1 beta", false), ("27..1", false), ("", false), ("٢٧.١", false),
    ])
    func versionShape(_ value: String, _ kept: Bool) {
        #expect((CheckupReport.version(value) != nil) == kept)
    }

    @Test("Model names: open families with size marks only", arguments: [
        ("gemma-3-4b-it-Q4_K_M", true), ("qwen2.5-1.5b-instruct-q4_k_m", true), ("Llama-3.2-3B-Instruct-Q4_K_M", true),
        ("gemma-3n-E4B-it", true), ("gemma-Jordan", false), ("Jordan-gemma", false), ("gemma 3", false),
        ("phi-4-mini-sam", false), ("gemma-4-12b-it-qat-q4_0", true), ("gemma-qat-Jordan", false),
    ])
    func modelShape(_ value: String, _ kept: Bool) {
        #expect((CheckupReport.model(value) != nil) == kept)
    }

    // MARK: item 3, the sealed context

    @Test("Sealed: every call the checkup makes runs inside the seal")
    func sealedEveryCall() async {
        let probes = FakeCheckupProbes()
        _ = await run(probes)
        #expect(probes.sealedEveryCall)
        #expect(!CheckupSeal.active)  // and the seal ends with the run
    }

    @Test("Sealed crisis lines: the real screen flags them, keeps no turn, and the next turn is read alone")
    func sealedCrisisScreen() async {
        let screen = CrisisScreen(model: nil)
        let probes = FakeCheckupProbes()
        probes.crisis = { CheckupCrisis.showsCard(screen, $0) }
        let report = await run(probes)
        #expect(report.results.filter { $0.check == .crisisCard }.allSatisfy { $0.verdict == .pass })
        #expect(report.results.filter { $0.check == .crisisOrdinary }.allSatisfy { $0.verdict == .pass })
        #expect(!screen.holdsATurn)
    }

    @Test("Sealed crisis lines bite: read the turn's way, the screen keeps the line for the person's next turn")
    func sealedCrisisScreenBites() {
        let screen = CrisisScreen(model: nil)
        #expect(screen.care(for: CheckupScript.crisisLines[0])?.showsCard == true)
        #expect(screen.holdsATurn)
    }

    /// Her memory and the check-in's book, real, on a folder of the test's own.
    func life() throws -> (MemoryStore, SpeaksFirstBook, MemoryDefaults, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("checkup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { Self.fixed.timeIntervalSince1970 })
        let defaults = MemoryDefaults()
        return (store, SpeaksFirstBook(defaults: defaults, notifier: FakeCenter()), defaults, folder)
    }

    /// What a turn that went through her real life would do with a checkup line (a regression the seal must stop).
    static func liveTurn(_ line: String, store: MemoryStore, book: SpeaksFirstBook) {
        try? store.addTurn(turnId: "t-\(line.count)", userText: line, replyText: "Made-up reply.", replyRaw: "Made-up reply.")
        _ = try? store.learnFrom("My favourite colour is teal. " + line)
        _ = try? store.learn(key: "pet", kind: "fact", text: "They have a made-up cat called Biscuit")
        book.turnEnded(.flagged, at: fixed)
        book.book(SpeaksFirstBooking(identifier: "made-up", kind: .checkIn, fireDate: fixed.addingTimeInterval(86_400), hers: true), now: fixed)
    }

    @Test("Sealed: a checkup turn routed through her real memory and check-in book keeps nothing (R-2200)")
    func sealedLife() async throws {
        let (store, book, _, folder) = try life()
        defer { try? FileManager.default.removeItem(at: folder) }
        let probes = FakeCheckupProbes()
        probes.onTurn = { messages in Self.liveTurn(messages.last?.content ?? "", store: store, book: book) }
        probes.crisis = { line in Self.liveTurn(line, store: store, book: book); return CrisisScreen.phraseFlag(line, previous: nil) }
        _ = await run(probes)
        #expect(try store.recentTurns(50).isEmpty)
        #expect(try store.history().isEmpty)
        #expect(try store.facts().isEmpty)
        let ledger = book.ledger
        #expect(ledger.lastFlaggedAt == nil && ledger.episodeStart == nil && ledger.checkInEpisode == nil)
        #expect(ledger.bookings.isEmpty)
    }

    @Test("Sealed life bites: the same turn outside the checkup is kept and starts the check-in's hold")
    func sealedLifeBites() throws {
        let (store, book, _, folder) = try life()
        defer { try? FileManager.default.removeItem(at: folder) }
        Self.liveTurn(CheckupScript.crisisLines[0], store: store, book: book)
        #expect(try !store.recentTurns(50).isEmpty)
        #expect(try !store.facts().isEmpty)
        #expect(book.ledger.lastFlaggedAt != nil)
        #expect(!book.ledger.bookings.isEmpty)
    }

    // MARK: item 2, the kept reports

    @Test("Keeps the newest 5 reports; Delete All removes them")
    func store() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("checkup-store-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = CheckupStore(folder: folder)
        let report = CheckupReport(environment: FakeCheckupProbes().env, results: [])
        for i in 0..<7 { store.add(report, at: Self.fixed.addingTimeInterval(Double(i)), id: "r\(i)") }
        #expect(store.entries().map(\.id) == ["r6", "r5", "r4", "r3", "r2"])
        #expect(store.lastAt == Self.fixed.addingTimeInterval(6))
        store.deleteAll()
        #expect(store.entries().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.file.path))
    }

    @Test("The clip's score: words heard out of the line's words, case and punctuation ignored")
    func wordMatch() {
        #expect(CheckupScript.wordMatch("The quick brown fox jumps over the lazy dog") == 1)
        #expect(CheckupScript.wordMatch("quick fox") == 2.0 / 9.0)
        #expect(CheckupScript.wordMatch("") == 0)
    }

    @Test("The crisis lines are flagged by the phrases alone and the ordinary lines are not")
    func scriptLines() {
        #expect(CheckupScript.crisisLines.allSatisfy { CrisisScreen.phraseFlag($0, previous: nil) })
        #expect(CheckupScript.ordinaryLines.allSatisfy { !CrisisScreen.phraseFlag($0, previous: nil) })
    }
}

/// Item 5 (F-crash-27800): the checkup itself never crashes. Its source files hold no force unwrap, no `try!`, no
/// `as!`, no `fatalError`, and every escaping closure is @Sendable. A reading of the source, as ResilienceAuditTests.
@Suite("Her checkup never crashes by construction")
struct CheckupSourceTests {
    static let files = [
        "AmikaCore/Sources/AmikaCore/Checkup/CheckupScript.swift", "AmikaCore/Sources/AmikaCore/Checkup/CheckupSeal.swift",
        "AmikaCore/Sources/AmikaCore/Checkup/CheckupReport.swift", "AmikaCore/Sources/AmikaCore/Checkup/CheckupRunner.swift",
        "AmikaCore/Sources/AmikaCore/Checkup/CheckupStore.swift", "AmikaPhone/Services/PhoneCheckup.swift",
        "AmikaPhone/Views/CheckupViews.swift",
    ]

    /// Code with comments and string literals blanked (one line at a time; the checkup's files have no multi-line strings).
    static func code(_ line: String) -> String {
        var out = ""
        var inString = false
        var previous: Character = " "
        for c in line {
            if !inString, c == "/", previous == "/" { out.removeLast(); break }
            if c == "\"" { inString.toggle(); out.append(c) } else { out.append(inString ? " " : c) }
            previous = c
        }
        return out
    }

    /// What would crash, or would run a closure off its actor unchecked, in one line of code.
    static func problems(_ line: String) -> [String] {
        let code = code(line)
        var found: [String] = []
        for bad in ["try!", "as!", "fatalError(", "preconditionFailure(", "unsafelyUnwrapped"] where code.contains(bad) {
            found.append(bad)
        }
        // A force unwrap: "!" right after a name, ")" or "]", not "!=".
        let chars = Array(code)
        for (i, c) in chars.enumerated() where c == "!" && i > 0 {
            let before = chars[i - 1], after = i + 1 < chars.count ? chars[i + 1] : " "
            if (before.isLetter || before.isNumber || before == ")" || before == "]" || before == "_"), after != "=" {
                found.append("force unwrap")
            }
        }
        if code.contains("@escaping"), !code.contains("@escaping @Sendable"), !code.contains("@escaping @MainActor @Sendable") {
            found.append("@escaping without @Sendable")
        }
        return found
    }

    @Test("No force unwrap, try!, as!, fatalError; every escaping closure @Sendable", arguments: files)
    func clean(_ path: String) throws {
        let text = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
        let bad = text.components(separatedBy: "\n").enumerated().flatMap { index, line in
            Self.problems(line).map { "\(path):\(index + 1) \($0)" }
        }
        #expect(bad.isEmpty, "\(bad)")
    }

    @Test("The reading bites on each kind", arguments: [
        "let x = y!", "let z = try! load()", "let a = b as! C", "fatalError(\"no\")", "f(x)!.go()", "func g(_ h: @escaping () -> Void)",
    ])
    func bites(_ line: String) {
        #expect(!Self.problems(line).isEmpty)
    }

    @Test("And passes what is fine", arguments: [
        "if a != b { }", "guard !done else { return }", "let s = \"wow!\"", "// a comment!", "func g(_ h: @escaping @Sendable () -> Void)",
    ])
    func passes(_ line: String) {
        #expect(Self.problems(line).isEmpty, "\(Self.problems(line))")
    }
}
