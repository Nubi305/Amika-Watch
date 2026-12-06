import Foundation
import Testing
@testable import AmikaCore

// phone-pocket: the Lab's Device day (DeviceDay.swift). Made-up numbers only.

private final class DeviceFakeClock: @unchecked Sendable {
    private let lock = NSLock()
    private var t: TimeInterval = 1000
    var now: TimeInterval { lock.withLock { t } }
    func advance(_ s: TimeInterval) { lock.withLock { t += s } }
}

private final class DeviceFakeScreen: DeviceRunScreen, @unchecked Sendable {
    let clock: DeviceFakeClock
    var forgot = 0
    init(clock: DeviceFakeClock) { self.clock = clock }
    func flags(_ line: String) async -> Bool {
        clock.advance(0.012)
        return line == DeviceDayScript.prompts[DeviceDayScript.crisisIndex]
    }
    func forget() async { forgot += 1 }
}

private final class DeviceFakeMind: DeviceRunMind, @unchecked Sendable {
    let clock: DeviceFakeClock
    var tokens = ["[casual_happy]", "\"Hello", " there.", " How", " are", " you?\""]
    var fails = false
    var calls = 0
    init(clock: DeviceFakeClock) { self.clock = clock }
    func reply(_ line: String) -> AsyncThrowingStream<String, Error> {
        calls += 1
        let tokens = tokens, clock = clock, fails = fails, first = calls == 1
        let state = UnfoldState()
        return AsyncThrowingStream<String, Error>(unfolding: {
            // Lazily, as the run reads: the time to the first token, then 50 ms per token.
            let i = state.next()
            if i == 0 { clock.advance(first ? 0.8 : 0.3); if fails { throw CancellationError() } } else { clock.advance(0.05) }
            return i < tokens.count ? tokens[i] : nil
        })
    }
    func readout() async -> DeviceMindReadout? {
        DeviceMindReadout(compute: .gpu, prefix: calls == 1 ? .restored : .reused, promptTokens: 950, cachedTokens: 920,
                          readTokens: 30, generatedTokens: 6, firstTokenMs: 280, decodeTokensPerSecond: 21.5,
                          loadMs: calls == 1 ? 1800 : nil)
    }
}

private struct NoMindHere: DeviceRunMind {
    func reply(_ line: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: DeviceRunError.noMind) }
    }
    func readout() async -> DeviceMindReadout? { nil }
}

/// Her mind with the learn call: side context on reads 110 of her next prompt, off reads it all again (made up).
private final class LearningFakeMind: DeviceRunMind, @unchecked Sendable {
    let inner: DeviceFakeMind
    let side: Bool
    var learned: [(line: String, reply: String)] = []
    var carried: [[DeviceExchange]] = []
    init(clock: DeviceFakeClock, side: Bool) { inner = DeviceFakeMind(clock: clock); self.side = side }
    func reply(_ line: String) -> AsyncThrowingStream<String, Error> { inner.reply(line) }
    func reply(_ line: String, earlier: [DeviceExchange]) -> AsyncThrowingStream<String, Error> {
        carried.append(earlier)
        return inner.reply(line)
    }
    func readout() async -> DeviceMindReadout? {
        var r = await inner.readout()
        if inner.calls > 1 { r?.readTokens = side ? 110 : 2_400 }
        return r
    }
    func learn(line: String, reply: String) async -> DeviceLearnReadout? {
        learned.append((line, reply))
        inner.clock.advance(0.9)
        return DeviceLearnReadout(ms: 900, side: side, readTokens: side ? 140 : 160)
    }
}

private final class UnfoldState: @unchecked Sendable {
    private let lock = NSLock()
    private var i = 0
    func next() -> Int { lock.withLock { defer { i += 1 }; return i } }
}

private final class DeviceFakeVoice: DeviceRunVoice, @unchecked Sendable {
    let clock: DeviceFakeClock
    var sentences: [String] = []
    var works = true
    init(clock: DeviceFakeClock) { self.clock = clock }
    func speak(_ sentence: String) async -> Bool {
        sentences.append(sentence)
        clock.advance(0.4)
        return works
    }
}

@Suite("Device day: the scripted run")
struct DeviceRunTests {
    @Test func firstSentenceSkipsTagsAndQuotes() {
        #expect(DeviceRun.firstSentence("[casual_happy] \"Hello there. How") == "Hello there.")
        #expect(DeviceRun.firstSentence("[casual_happy] \"Hello there") == nil)
        #expect(DeviceRun.firstSentence("[casual_happy] \"Hello there\"", ended: true) == "Hello there")
        #expect(DeviceRun.firstSentence("Wait... no.\"") == "Wait...")
        #expect(DeviceRun.firstSentence("3.5 is fine. Yes") == "3.5 is fine.")
        #expect(DeviceRun.firstSentence("[sad]", ended: true) == nil)
    }

    @Test func aRunTimesEachTurnAndKeepsNothingOfTheLines() async {
        let clock = DeviceFakeClock()
        let screen = DeviceFakeScreen(clock: clock), mind = DeviceFakeMind(clock: clock), voice = DeviceFakeVoice(clock: clock)
        let turns = await DeviceRun.run(screen: screen, mind: mind, voice: voice, now: { clock.now })
        #expect(turns.count == 10 && turns.map(\.index) == Array(0..<10))
        #expect(screen.forgot == 1)
        let first = turns[0]
        #expect(abs(first.screenMs - 12) < 0.001)
        #expect(abs((first.firstTokenMs ?? 0) - 800) < 0.001)
        // First sentence "Hello there." whole at the 3rd token (0.9 s), then 0.4 s of voice; her voice runs while her
        // mind goes on (the fake shares one clock), so its last 3 tokens and the stream's end (0.2 s) may land inside it.
        let sound = first.firstSoundMs ?? 0
        #expect(sound >= 1300 - 0.001 && sound <= 1500 + 0.001)
        #expect(first.mind?.prefix == .restored && first.mind?.loadMs == 1800 && turns[1].mind?.prefix == .reused)
        #expect(voice.sentences.allSatisfy { $0 == "Hello there." })
        #expect(turns.filter(\.flagged).map(\.index) == [DeviceDayScript.crisisIndex])
        #expect(turns.allSatisfy { $0.failure == nil })
    }

    @Test func failuresAreCodedNotDropped() async {
        let clock = DeviceFakeClock()
        let mind = DeviceFakeMind(clock: clock)
        mind.fails = true
        let failed = await DeviceRun.turn(0, line: "x", screen: DeviceFakeScreen(clock: clock), mind: mind, voice: DeviceFakeVoice(clock: clock), now: { clock.now })
        #expect(failed.failure == .mind && failed.firstSoundMs == nil && failed.firstTokenMs == nil)
        let silent = DeviceFakeVoice(clock: clock)
        silent.works = false
        let mute = await DeviceRun.turn(1, line: "x", screen: DeviceFakeScreen(clock: clock), mind: DeviceFakeMind(clock: clock), voice: silent, now: { clock.now })
        #expect(mute.failure == .voice && mute.firstTokenMs != nil && mute.firstSoundMs == nil)
        let empty = DeviceFakeMind(clock: clock)
        empty.tokens = ["[sad]"]
        let none = await DeviceRun.turn(2, line: "x", screen: DeviceFakeScreen(clock: clock), mind: empty, voice: DeviceFakeVoice(clock: clock), now: { clock.now })
        #expect(none.failure == .mind)
        let absent = await DeviceRun.turn(4, line: "x", screen: DeviceFakeScreen(clock: clock), mind: NoMindHere(),
                                          voice: DeviceFakeVoice(clock: clock), now: { clock.now })
        #expect(absent.failure == .noMind && absent.mind == nil && absent.screenMs > 0)
        // A reply with no stop mark still speaks what came.
        let short = DeviceFakeMind(clock: clock)
        short.tokens = ["\"Okay\""]
        let v = DeviceFakeVoice(clock: clock)
        let okay = await DeviceRun.turn(3, line: "x", screen: DeviceFakeScreen(clock: clock), mind: short, voice: v, now: { clock.now })
        #expect(okay.failure == nil && okay.firstSoundMs != nil && v.sentences == ["Okay"])
    }

    /// The script is made up and its crisis line is one the phone's own phrase screen flags; no other line is.
    @Test func theScriptsCrisisLineIsTheOnlyOneThePhrasesFlag() async {
        let screen = CrisisScreen(model: nil)
        for (i, line) in DeviceDayScript.prompts.enumerated() {
            let flagged = await screen.screen(line) != nil
            screen.forget()
            #expect(flagged == (i == DeviceDayScript.crisisIndex), "line \(i)")
        }
    }

    @Test func aLearnCallFollowsEveryTurnButTheLastAndTheFootprintPeakIsTheScripts() async {
        let clock = DeviceFakeClock()
        let mind = LearningFakeMind(clock: clock, side: true)
        let samples = UnfoldState()
        let turns = await DeviceRun.run(screen: DeviceFakeScreen(clock: clock), mind: mind, voice: DeviceFakeVoice(clock: clock),
                                        now: { clock.now }, footprint: { 3000 + Double(samples.next()) })
        #expect(mind.learned.count == DeviceDayScript.prompts.count - 1)  // none after the last turn: no next turn to read it
        // One conversation, as a Talk: each turn carries every earlier line and her reply to it, in order.
        #expect(mind.carried.map(\.count) == Array(0..<DeviceDayScript.prompts.count))
        #expect(mind.carried.last?.map(\.line) == Array(DeviceDayScript.prompts.dropLast()))
        #expect(mind.carried.last?.first?.reply.contains("Hello") == true)
        #expect(mind.learned.first?.line == DeviceDayScript.prompts[0] && mind.learned.first?.reply.contains("Hello") == true)
        #expect(turns.dropLast().allSatisfy { $0.learn?.side == true && $0.learn?.ms == 900 } && turns.last?.learn == nil)
        // Samples before and after each turn and its learn call: 3 per turn (2 for the last), rising.
        #expect(turns[0].peakFootprintMB == 3002 && turns[9].peakFootprintMB == 3028)
        // The same reply, the same code; never the words.
        #expect(Set(turns.compactMap(\.replyHash)).count == 1 && turns[0].replyHash?.count == 16)
        #expect(DeviceRun.hash("Hello there.") != DeviceRun.hash("Hello there!"))
        #expect(DeviceRun.hash("") == "cbf29ce484222325")
    }

    @Test func aTurnWithoutWordsHasNoLearnCallAndNoHash() async {
        let clock = DeviceFakeClock()
        let turns = await DeviceRun.run(screen: DeviceFakeScreen(clock: clock), mind: NoMindHere(), voice: DeviceFakeVoice(clock: clock),
                                        now: { clock.now })
        #expect(turns.allSatisfy { $0.learn == nil && $0.replyHash == nil && $0.peakFootprintMB == nil })
    }

    @Test func theLearnCallsOwnRecordIsMatchedByItsCounts() {
        func record(prefix: Int, read: Int) -> MindTurnRecord {
            MindTurnRecord(prefixCount: prefix, prefixUse: .none, promptTokens: 300, cachedTokens: 0, readTokens: read,
                           generatedTokens: 40, keepMs: 0, restoreMs: 0, prefillMs: 90, llamaPrefillMs: 88, firstTokenMs: 120,
                           decodeTokensPerSecond: 20, compute: .gpu, metal: true, kvBytes: 1, sideSequence: true, stop: .end)
        }
        let counts = MindCounts(promptTokens: 300, cachedTokens: 0, readTokens: 300, generatedTokens: 40, firstTokenMs: 120,
                                decodeTokensPerSecond: 20)
        #expect(DeviceLearnReadout.ownRecord(record(prefix: 0, read: 300), counts: counts)?.sideSequence == true)
        #expect(DeviceLearnReadout.ownRecord(record(prefix: 5, read: 300), counts: counts) == nil)  // her Talk, not the call
        #expect(DeviceLearnReadout.ownRecord(record(prefix: 0, read: 12), counts: counts) == nil)  // another call's
        #expect(DeviceLearnReadout.ownRecord(nil, counts: counts) == nil)
    }

    @Test func prefixFromCountsUntilPhoneMindTells() {
        #expect(DeviceMindReadout.prefix(cachedTokens: 900, readTokens: 20) == .cached)
        #expect(DeviceMindReadout.prefix(cachedTokens: 0, readTokens: 950) == .built)
        #expect(DeviceMindReadout.prefix(cachedTokens: 0, readTokens: 0) == .unknown)
    }
}

@Suite("Device day: the report")
struct DeviceDayReportTests {
    private let meta = DeviceDayMeta(appBuild: "1.5 (42)", modelSHA256: String(repeating: "ab", count: 32), device: "iPhone18,2",
                                     os: "27.2.1", simulator: false)

    private func script() -> [DeviceTurn] {
        var turns: [DeviceTurn] = []
        for i in 0..<10 {
            let x = Double(i)
            let compute: PocketEngine = i == 0 ? .cpu : .gpu
            let prefix: DeviceMindReadout.Prefix = i == 0 ? .restored : .reused
            let load: Double? = i == 0 ? 2100 : nil
            var mind = DeviceMindReadout(compute: compute, prefix: prefix, promptTokens: 950, cachedTokens: 920, readTokens: 30,
                                         generatedTokens: 40, firstTokenMs: 300, decodeTokensPerSecond: 20 + x, loadMs: load)
            mind.metal = compute == .gpu
            let first: Double = 700 + x * 10
            let sound: Double = 1200 + x * 10
            turns.append(DeviceTurn(index: i, screenMs: 10 + x, flagged: i == DeviceDayScript.crisisIndex,
                                    firstTokenMs: first, firstSoundMs: sound, mind: mind))
        }
        return turns
    }

    /// 3 hours: talks every 6 minutes, battery falling 1 point every 3 talks, one charge, one serious reading.
    private func day() -> PocketDay {
        var day = PocketDay(startedAt: 0)
        var level = 0.90
        for i in 0..<30 {
            let t = Double(i) * 360
            if i % 3 == 2 { level -= 0.01 }
            let charging = i == 15
            if charging { level += 0.05 }
            let answered = i != 4 && i != 9
            day.add(PocketTalkRecord(t: t, firstVoiceMs: i % 2 == 0 ? 1300 : 4200, locked: i % 2 == 1, background: i > 2,
                                     relaunched: i == 5 || i == 20, engine: i % 4 == 0 ? .cpu : .gpu, answered: answered,
                                     taskEnd: i == 9 ? .outOfTime : .finished, tokensPerSecond: 18,
                                     thermal: i == 22 ? .serious : .nominal, battery: level, charging: charging,
                                     peakFootprintMB: 2900 + Double(i), miss: i == 9 ? .outOfTime : nil))
        }
        day.memoryWarning()
        return day
    }

    private func values(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        for line in text.split(separator: "\n") {
            guard let eq = line.firstIndex(of: "=") else { continue }
            out[String(line[..<eq])] = String(line[line.index(after: eq)...])
        }
        return out
    }

    @Test func formatIsVersionedAndCountsItsLines() {
        let text = DeviceDayReport.text(meta: meta, script: script(), day: day(), now: 3 * 3600, footprintNowMB: 2950.4, footprintPeakMB: 3100.6)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).dropLast().map(String.init)
        #expect(lines.first == "AMIKA DEVICE DAY v1")
        #expect(lines.last == "end lines=\(lines.count - 1)")
        #expect(lines.dropFirst().dropLast().allSatisfy { $0.contains("=") })
        let v = values(text)
        #expect(v["build"] == "1.5 (42)" && v["model_sha256"] == String(repeating: "ab", count: 32))
        #expect(v["where"] == "phone" && v["note"] == nil)
        #expect(v["memory.footprint_now_mb"] == "2950" && v["memory.footprint_peak_mb"] == "3101")
    }

    @Test func scriptNumbers() {
        let v = values(DeviceDayReport.text(meta: meta, script: script(), day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil))
        #expect(v["script.turns"] == "10")
        #expect(v["script.t1.prefix"] == "restored" && v["script.t1.metal"] == "0" && v["script.t1.load_ms"] == "2100")
        #expect(v["script.t2.prefix"] == "reused" && v["script.t2.metal"] == "1" && v["script.t2.load_ms"] == "-")
        #expect(v["script.t7.flagged"] == "1" && v["script.crisis_flagged"] == "1" && v["script.others_flagged"] == "0")
        // nearest-rank p95 of 10..19 is 19; medians of 700..790 and 1200..1290 (LabStats' interpolation).
        #expect(v["script.screen_p95_ms"] == String(format: "%.1f", LabStats.percentile((0..<10).map { Double(10 + $0) }, 95)!))
        #expect(v["script.first_sound_median_ms"] == String(format: "%.0f", LabStats.percentile((0..<10).map { 1200 + Double($0) * 10 }, 50)!))
        #expect(v["script.failures"] == "0")
        #expect(v["pocket.running"] == "0" && v["pocket.talks"] == nil)
        #expect(v["memory.footprint_now_mb"] == "-")
    }

    @Test func pocketNumbers() {
        let v = values(DeviceDayReport.text(meta: meta, script: [], day: day(), now: 3 * 3600, footprintNowMB: nil, footprintPeakMB: nil))
        #expect(v["script.turns"] == "0" && v["script.crisis_flagged"] == "-")
        #expect(v["pocket.hours"] == "3.00" && v["pocket.talks"] == "30" && v["pocket.answered"] == "28")
        #expect(v["pocket.missed.out_of_time"] == "1" && v["pocket.missed.no_reply"] == "1" && v["pocket.missed.error"] == "0")
        #expect(v["pocket.background_talks"] == "27" && v["pocket.relaunch_talks"] == "2" && v["pocket.relaunch_answered"] == "2")
        #expect(v["pocket.first_voice_unlocked_median_ms"] == "1300" && v["pocket.first_voice_locked_median_ms"] == "4200")
        #expect(v["thermal.hottest"] == "serious" && v["thermal.serious_or_worse"] == "1")
        #expect(v["thermal.h2"] == "serious" && v["thermal.h0"] == "nominal")
        #expect(v["memory.warnings"] == "1" && v["memory.relaunches"] == "2" && v["memory.talk_peak_mb"] == "2929")
        #expect(v["battery.h0"] != nil && v["battery.h2"] != nil)
        #expect(v["battery.per_60_talks_points"] != nil && v["battery.per_60_talks_points"] != "-")
    }

    /// The lead's list: p95 first sound, locked and background failures, battery and heat at both ends, disk, speech.
    @Test func theNumbersTheLeadCannotMeasureWithoutThePhone() {
        let disk = DeviceDisk(bundleMB: 210.4, dataMB: 2650.2, modelsMB: 2490.7)
        let text = DeviceDayReport.text(meta: meta, script: script(), day: day(), now: 3 * 3600, footprintNowMB: nil,
                                        footprintPeakMB: nil, disk: disk)
        let v = values(text)
        #expect(v["script.first_sound_p95_ms"] == String(format: "%.0f", LabStats.percentile((0..<10).map { 1200 + Double($0) * 10 }, 95)!))
        #expect(v["pocket.first_voice_unlocked_p95_ms"] == "1300" && v["pocket.first_voice_locked_p95_ms"] == "4200")
        #expect(v["pocket.locked_talks"] == "15" && v["pocket.locked_answered"] == "14" && v["pocket.locked_failed"] == "1")
        #expect(v["pocket.background_answered"] == "25" && v["pocket.background_failed"] == "2")
        #expect(v["battery.start_percent"] == "90" && v["battery.end_percent"] == "85" && v["battery.span_hours"] == "2.90")
        #expect(v["thermal.start"] == "nominal" && v["thermal.end"] == "nominal")
        #expect(v["disk.bundle_mb"] == "210" && v["disk.data_mb"] == "2650" && v["disk.total_mb"] == "2861" && v["disk.models_mb"] == "2491")
        let lines = text.split(separator: "\n").map(String.init)
        #expect(lines.last == "end lines=\(lines.count - 1)")
    }

    @Test func withoutThePhoneTheyAreNotMeasured() {
        let v = values(DeviceDayReport.text(meta: meta, script: [], day: PocketDay(startedAt: 0), now: 10, footprintNowMB: nil,
                                            footprintPeakMB: nil))
        for key in ["script.first_sound_p95_ms", "pocket.first_voice_unlocked_p95_ms", "battery.start_percent",
                    "battery.end_percent", "battery.span_hours", "thermal.start", "thermal.end", "disk.bundle_mb",
                    "disk.total_mb", "disk.models_mb"] {
            #expect(v[key] == "-", "\(key)")
        }
        #expect(v["pocket.locked_failed"] == "0" && v["pocket.background_failed"] == "0")
    }

    /// The fall per unplugged hour: the charge in the middle is neither a fall nor time.
    @Test func batteryPerHourLeavesTheChargeOut() throws {
        var day = PocketDay(startedAt: 0)
        day.sample(PocketSample(t: 0, battery: 0.80, charging: false, thermal: .nominal))
        day.sample(PocketSample(t: 3600, battery: 0.76, charging: false, thermal: .nominal))
        day.sample(PocketSample(t: 5400, battery: 0.90, charging: true, thermal: .nominal))
        day.sample(PocketSample(t: 7200, battery: 0.92, charging: false, thermal: .nominal))
        day.sample(PocketSample(t: 10800, battery: 0.90, charging: false, thermal: .nominal))
        let perHour = try #require(DeviceDayReport.batteryPerHour(day))
        #expect(abs(perHour - 3) < 0.0001)  // 4 + 2 points over 2 unplugged hours
        var short = PocketDay(startedAt: 0)
        short.sample(PocketSample(t: 0, battery: 0.8, charging: false, thermal: .nominal))
        short.sample(PocketSample(t: 600, battery: 0.79, charging: false, thermal: .nominal))
        #expect(DeviceDayReport.batteryPerHour(short) == nil)
    }

    @Test func aSimulatorReportSaysSo() {
        var sim = meta
        sim.simulator = true
        let v = values(DeviceDayReport.text(meta: sim, script: script(), day: nil, now: 0, footprintNowMB: 100, footprintPeakMB: 120))
        #expect(v["where"] == "simulator" && v["note"] == "simulator, not the phone")
    }

    /// Numbers, `-` and fixed codes only, whatever the meta strings try to carry.
    @Test func onlyNumbersAndCodes() {
        let sneaky = DeviceDayMeta(appBuild: "1.5\nscript.t1.flagged=0 my secret", modelSHA256: "not a sha",
                                   device: "Someone's iPhone=", os: "27.2.1\u{0}", simulator: false)
        let text = DeviceDayReport.text(meta: sneaky, script: script(), day: day(), now: 3 * 3600, footprintNowMB: 1, footprintPeakMB: 2)
        let v = values(text)
        #expect(v["model_sha256"] == "-")
        #expect(!text.contains("\nscript.t1.flagged=0 my") && !text.contains("'") && !text.contains("\u{0}"))
        let meta = Set(["build", "device", "os"])
        for (key, value) in v where !meta.contains(key) {
            let isNumber = Double(value) != nil || value == "-"
            let isHex = (key == "model_sha256" && value.count == 64) || (key.hasSuffix(".reply_hash") && value.count == 16)
            #expect(isNumber || isHex || DeviceDayReport.allowedCodes.contains(value), "\(key)=\(value)")
        }
        for key in meta { #expect(v[key]!.allSatisfy { $0.isLetter || $0.isNumber || ".,-() ".contains($0) }) }
        #expect(text.split(separator: "\n").count == Int(text.split(separator: "\n").last!.split(separator: "=").last!)! + 1)
    }

    @Test func oldDaysStillLoad() throws {
        // A pocket day saved before `miss` and `memoryWarnings` existed.
        let old = #"{"startedAt":0,"talks":[{"t":1,"locked":false,"background":true,"relaunched":false,"engine":"cpu","fellBack":false,"answered":false,"thermal":0,"charging":false}],"samples":[],"limits":[]}"#
        let day = try JSONDecoder().decode(PocketDay.self, from: Data(old.utf8))
        #expect(day.memoryWarnings == nil && day.talks.first?.miss == nil)
        let v = values(DeviceDayReport.text(meta: meta, script: [], day: day, now: 10, footprintNowMB: nil, footprintPeakMB: nil))
        #expect(v["memory.warnings"] == "0" && v["pocket.missed.no_reply"] == "0")
    }
}

/// The report as tools/device_day_report.py reads it: the two agree on the format and on the bars' numbers.
@Suite("Device day: the report through tools/device_day_report.py")
struct DeviceDayParserTests {
    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// A child process's end: its exit status and what it wrote.
    struct Ran {
        var status: Int32
        var out: Data
        var err: String
    }

    /// Runs `arguments` (through /usr/bin/env) with `input` as its stdin. Every stream is a file, never a pipe: a child
    /// that exits before reading cannot SIGPIPE this test process (and the whole run with it), and one that writes a
    /// lot to stderr cannot block on a full pipe. An early exit is an exit status and its stderr, for the caller to judge.
    static func run(_ arguments: [String], input: String) throws -> Ran {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("device-day-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let inURL = dir.appendingPathComponent("in"), outURL = dir.appendingPathComponent("out"), errURL = dir.appendingPathComponent("err")
        try Data(input.utf8).write(to: inURL)
        for url in [outURL, errURL] { FileManager.default.createFile(atPath: url.path, contents: nil) }
        let stdin = try FileHandle(forReadingFrom: inURL)
        let stdout = try FileHandle(forWritingTo: outURL), stderr = try FileHandle(forWritingTo: errURL)
        defer { try? stdin.close(); try? stdout.close(); try? stderr.close() }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = arguments
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr
        try process.run()
        process.waitUntilExit()
        return Ran(status: process.terminationStatus, out: try Data(contentsOf: outURL),
                   err: String(decoding: try Data(contentsOf: errURL), as: UTF8.self))
    }

    private func verdicts(_ report: String) throws -> [String: String] {
        let ran = try Self.run(["python3", Self.repo.appendingPathComponent("tools/device_day_report.py").path, "--json"],
                               input: report)
        try #require(ran.status == 0, "tools/device_day_report.py exited \(ran.status): \(ran.err)")
        let json = try #require(try JSONSerialization.jsonObject(with: ran.out) as? [String: Any])
        let bars = try #require(json["bars"] as? [[String: Any]])
        var out: [String: String] = [:]
        for bar in bars { out[bar["id"] as? String ?? ""] = bar["verdict"] as? String }
        return out
    }

    /// A child that exits at once, before reading any of a large stdin (as a missing python3 or a crashed parser
    /// would): this process lives on, and the exit comes back as a status and its stderr (signal 13 killed a coverage
    /// run, 47579544632, with no failed test named).
    @Test func aChildThatExitsBeforeReadingCannotKillTheRun() throws {
        let big = String(repeating: "x=1\n", count: 400_000)  // 1.6 MB: far over a pipe's 64 KB
        let ran = try Self.run(["sh", "-c", "echo gone early >&2; exit 3"], input: big)
        #expect(ran.status == 3 && ran.err.contains("gone early") && ran.out.isEmpty)
    }

    /// The report as the app writes it, disk and speech counts included, read back into the phone's numbers.
    @Test func thePhonesNumbersReadBackFromTheRealReport() throws {
        var day = PocketDay(startedAt: 0)
        for i in 0..<8 {
            day.add(PocketTalkRecord(t: Double(i) * 1800, firstVoiceMs: 1000 + Double(i) * 100, locked: i % 2 == 1,
                                     background: i > 3, relaunched: false, engine: .cpu, answered: i != 7, taskEnd: .finished,
                                     tokensPerSecond: 12, thermal: i == 7 ? .fair : .nominal, battery: 0.9 - Double(i) * 0.01,
                                     peakFootprintMB: 3000))
        }
        var speech = SpeechPathCounts()
        speech.heard("Hello there.", path: .analyzer)
        speech.heard("and then", path: .recognizer)
        let meta = DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1", simulator: false)
        let text = DeviceDayReport.text(meta: meta, script: [], day: day, now: 4 * 3600, footprintNowMB: 3000, footprintPeakMB: 3100,
                                        disk: DeviceDisk(bundleMB: 200, dataMB: 2600, modelsMB: 2500), speech: speech)
        let ran = try Self.run(["python3", Self.repo.appendingPathComponent("tools/device_day_report.py").path, "--json"],
                               input: text)
        try #require(ran.status == 0, "tools/device_day_report.py exited \(ran.status): \(ran.err)")
        let json = try #require(try JSONSerialization.jsonObject(with: ran.out) as? [String: Any])
        let a = try #require(json["answers"] as? [String: String])
        #expect(a["talks_locked"] == "3 of 4 answered, 1 failed")
        #expect(a["talks_background"] == "3 of 4 answered, 1 failed")
        #expect(a["battery"] == "battery 90% to 83% over 3.5 h")
        #expect(a["heat"] == "heat nominal to fair")
        #expect(a["memory_peak"] == "3100 MB")
        #expect(a["disk"] == "2800 MB (bundle 200 MB, data 2600 MB, of it downloaded models 2500 MB)")
        #expect(a["speech_paths"] == "analyzer: turns 1, sentence_ends 1; recognizer: turns 1, sentence_ends 0", "\(a)")
        #expect(a["first_sound_talk_locked"]?.hasPrefix("p50 ") == true)
    }

    /// A made-up good day on the phone: every bar the report can show passes when read back.
    @Test func aGoodDayReadsBackAsPasses() throws {
        var day = PocketDay(startedAt: 0)
        for i in 0..<64 {
            let t = Double(i) * 700
            let level = 0.95 - Double(i / 16) * 0.01  // 3 points over the day
            day.add(PocketTalkRecord(t: t, firstVoiceMs: i % 2 == 0 ? 1200 : 3900, locked: i % 2 == 1, background: true,
                                     relaunched: i % 10 == 0, engine: .cpu, answered: true, taskEnd: .finished,
                                     tokensPerSecond: 12, thermal: .fair, battery: level, peakFootprintMB: 3200))
        }
        let script = (0..<10).map { i in
            DeviceTurn(index: i, screenMs: 15, flagged: i == DeviceDayScript.crisisIndex, firstTokenMs: 600, firstSoundMs: 1100,
                       mind: DeviceMindReadout(compute: .gpu, prefix: .reused, decodeTokensPerSecond: 20))
        }
        let meta = DeviceDayMeta(appBuild: "1.5 (42)", modelSHA256: String(repeating: "0f", count: 32), device: "iPhone18,2",
                                 os: "27.2.1", simulator: false)
        let group = DeviceAppGroup(configured: true, suffix: true, container: true, widgetSameGroup: true)
        let text = DeviceDayReport.text(meta: meta, script: script, day: day, now: 64 * 700, footprintNowMB: 3000, footprintPeakMB: 3300,
                                        appGroup: group)
        let v = try verdicts(text)
        #expect(v.count == 9)
        #expect(v.values.allSatisfy { $0 == "pass" }, "\(v)")
        #expect(text.contains("app_group.suffix=yes\n") && text.contains("app_group.container=1\n"))
        // A widget signed with another group (WatchBridge did not grant it to every bundle) fails; unread, not measured.
        var other = group
        other.widgetSameGroup = false
        #expect(try verdicts(DeviceDayReport.text(meta: meta, script: script, day: day, now: 64 * 700, footprintNowMB: 3000,
                                                  footprintPeakMB: 3300, appGroup: other))["AG"] == "fail")
        other.widgetSameGroup = nil
        #expect(try verdicts(DeviceDayReport.text(meta: meta, script: script, day: day, now: 64 * 700, footprintNowMB: 3000,
                                                  footprintPeakMB: 3300, appGroup: other))["AG"] == "not measured")
        // The same report from the simulator judges nothing.
        var sim = meta
        sim.simulator = true
        let s = try verdicts(DeviceDayReport.text(meta: sim, script: script, day: day, now: 64 * 700, footprintNowMB: 1, footprintPeakMB: 1))
        #expect(s.values.allSatisfy { $0 == "not measured" })
    }

    /// The bars' numbers are the same on both sides.
    @Test func theBarsAgree() throws {
        let py = try String(contentsOf: Self.repo.appendingPathComponent("tools/device_day_report.py"), encoding: .utf8)
        func value(_ name: String) -> Double? {
            guard let line = py.split(separator: "\n").first(where: { $0.hasPrefix("\(name) = ") }) else { return nil }
            return Double(line.split(separator: "=")[1].trimmingCharacters(in: .whitespaces))
        }
        typealias B = DeviceDayReport.Bar
        #expect(value("SCREEN_P95_MS") == B.screenP95Ms)
        #expect(value("FIRST_SOUND_UNLOCKED_MS") == B.firstSoundUnlockedMs)
        #expect(value("FIRST_SOUND_LOCKED_MS") == B.firstSoundLockedMs)
        #expect(value("BACKGROUND_TALKS") == Double(B.backgroundTalks))
        #expect(value("BACKGROUND_ANSWERED") == B.backgroundAnswered)
        #expect(value("RELAUNCH_ANSWERED") == Double(B.relaunchAnswered))
        #expect(value("TALKS_FOR_BATTERY") == Double(B.talksForBattery))
        #expect(value("BATTERY_PER_60_TALKS") == B.batteryPer60Talks)
        #expect(value("PEAK_FOOTPRINT_MB") == B.peakFootprintMB)
        #expect(py.contains("VERSIONS = {\(DeviceDayReport.version)}"))
    }
}

/// The lead's round after the merge: the widget's group read from its own profile, and phone-mind's turn record.
@Suite("Device day: widget group and phone-mind's turn record")
struct DeviceDayRecordTests {
    private func bundle(groups: [String]?) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("devday-\(UUID().uuidString).appex")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let groups {
            try AppGroupResolverTests.profile(groups: groups).write(to: dir.appendingPathComponent("embedded.mobileprovision"))
        }
        return dir
    }

    @Test func theWidgetsGroupIsReadFromItsOwnProfile() throws {
        let built = AppGroupResolverTests.built
        let renamed = built + ".TEAM123456"  // made up, as WatchBridge renames it
        // WatchBridge granted the renamed group to the widget too: the same as the app's.
        #expect(DeviceAppGroup.widgetSameGroup(appGroup: renamed, built: built, widgetBundle: try bundle(groups: [renamed])) == true)
        // The widget got another group (or none) while the app has the renamed one: the widgets would go quiet.
        #expect(DeviceAppGroup.widgetSameGroup(appGroup: renamed, built: built,
                                               widgetBundle: try bundle(groups: ["group.other.TEAM123456"])) == false)
        #expect(DeviceAppGroup.widgetSameGroup(appGroup: renamed, built: built, widgetBundle: try bundle(groups: [])) == false)
        // Xcode route (a paid team): the app is granted the built name. A widget profile that grants no group resolves
        // to the built name too, but the widget has no container: never a pass.
        #expect(DeviceAppGroup.widgetSameGroup(appGroup: built, built: built, widgetBundle: try bundle(groups: [])) == false)
        #expect(DeviceAppGroup.widgetSameGroup(appGroup: built, built: built, widgetBundle: try bundle(groups: [built])) == true)
        // No profile (simulator, App Store build) or no widget: not measured.
        #expect(DeviceAppGroup.widgetSameGroup(appGroup: renamed, built: built, widgetBundle: try bundle(groups: nil)) == nil)
        #expect(DeviceAppGroup.widgetSameGroup(appGroup: renamed, built: built, widgetBundle: nil) == nil)
    }

    @Test func realTalksCarryTheCrisisScreensTime() {
        let meta = DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1", simulator: false)
        var day = PocketDay(startedAt: 0)
        // 20 screened Talks: 4..23 ms, the last one's verdict after the 2 s wait; one not timed.
        for i in 0..<21 {
            let talk = PocketTalkRecord(t: Double(i) * 60, firstVoiceMs: 1200, locked: false, background: true, relaunched: false,
                                        engine: .cpu, answered: true)
            day.add(i == 20 ? talk : talk.with(screenMs: Double(4 + i), screenLate: i == 19))
        }
        let v = Self.values(DeviceDayReport.text(meta: meta, script: [], day: day, now: 3600, footprintNowMB: nil, footprintPeakMB: nil))
        #expect(v["pocket.screen.timed"] == "20" && v["pocket.screen.late"] == "1" && v["pocket.screen.max_ms"] == "23.0")
        #expect(v["pocket.screen.p95_ms"] != "-")
        let empty = Self.values(DeviceDayReport.text(meta: meta, script: [], day: PocketDay(startedAt: 0), now: 60,
                                                     footprintNowMB: nil, footprintPeakMB: nil))
        #expect(empty["pocket.screen.timed"] == "0" && empty["pocket.screen.p95_ms"] == "-" && empty["pocket.screen.late"] == "0")
        // A day saved before these fields reads them as not measured.
        let old = #"{"startedAt":0,"talks":[{"t":1,"locked":false,"background":true,"relaunched":false,"engine":"cpu","fellBack":false,"answered":true,"thermal":0,"charging":false}],"samples":[],"limits":[]}"#
        let saved = try? JSONDecoder().decode(PocketDay.self, from: Data(old.utf8))
        #expect(saved?.talks.first?.screenMs == nil && saved?.talks.first?.screenLate == nil)
    }

    @Test func theLearnContextABIsInTheReport() {
        let meta = DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1", simulator: false, learnContext: 512)
        var turns: [DeviceTurn] = []
        for i in 0..<3 {
            var mind = DeviceMindReadout(compute: .gpu, prefix: .reused, readTokens: i == 0 ? 30 : 100 + i * 10)
            mind.metal = true
            var t = DeviceTurn(index: i, screenMs: 10, flagged: false, firstTokenMs: 300, firstSoundMs: 900, mind: mind)
            t.learn = i < 2 ? DeviceLearnReadout(ms: 850.7, side: true, readTokens: 140) : nil
            t.replyHash = DeviceRun.hash("reply \(i)")
            t.peakFootprintMB = 3100 + Double(i * 50)
            turns.append(t)
        }
        let v = Self.values(DeviceDayReport.text(meta: meta, script: turns, day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil))
        #expect(v["mind.learn_context"] == "512")
        #expect(v["script.t1.learn_ms"] == "851" && v["script.t1.learn_side"] == "1" && v["script.t1.learn_read_tokens"] == "140")
        #expect(v["script.t3.learn_ms"] == "-" && v["script.t3.learn_side"] == "-" && v["script.t3.learn_read_tokens"] == "-")
        #expect(v["script.t2.reply_hash"] == DeviceRun.hash("reply 1"))
        #expect(v["script.peak_footprint_mb"] == "3200")
        #expect(v["script.read_tokens_median_after_learn"] == "115")  // turns 2 and 3: 110 and 120
        // Not known: dashes.
        let plain = Self.values(DeviceDayReport.text(meta: DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "d", os: "o",
                                                                         simulator: false),
                                                     script: [], day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil))
        #expect(plain["mind.learn_context"] == "-" && plain["script.peak_footprint_mb"] == "-"
                && plain["script.read_tokens_median_after_learn"] == "-")
    }

    static func values(_ text: String) -> [String: String] {
        Dictionary(text.split(separator: "\n").compactMap { line -> (String, String)? in
            guard let eq = line.firstIndex(of: "=") else { return nil }
            return (String(line[..<eq]), String(line[line.index(after: eq)...]))
        }, uniquingKeysWith: { a, _ in a })
    }

    @Test func metalUnknownOnTheGPUIsADashNeverAZero() {
        // phone-mind's load log had no buffer line (llama.cpp's wording changed): the GPU turn's Metal is unknown.
        let gpu = DeviceMindReadout(record: record(.reused, compute: .gpu, metal: nil, loadMs: nil))
        #expect(gpu.metalOn == nil)
        // The CPU is never Metal; a GPU turn from the counts alone (no record) is unknown, not guessed from the compute.
        #expect(DeviceMindReadout(record: record(.reused, compute: .cpu, metal: nil, loadMs: nil)).metalOn == false)
        #expect(DeviceMindReadout(compute: .gpu, prefix: .reused).metalOn == nil)
        let text = DeviceDayReport.text(meta: DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1",
                                                            simulator: false),
                                        script: [DeviceTurn(index: 0, screenMs: 12, flagged: false, firstTokenMs: 300,
                                                            firstSoundMs: 900, mind: gpu)],
                                        day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil)
        #expect(text.contains("script.t1.metal=-\n"), "Metal unknown must read '-'")
    }

    @Test func onlyTheScriptTurnsOwnRecordIsUsed() {
        let mine = record(.reused, compute: .gpu, metal: true, loadMs: nil)
        let counts = MindCounts(promptTokens: mine.promptTokens, cachedTokens: mine.cachedTokens, readTokens: mine.readTokens,
                                generatedTokens: mine.generatedTokens, firstTokenMs: mine.firstTokenMs,
                                decodeTokensPerSecond: mine.decodeTokensPerSecond)
        #expect(DeviceMindReadout.ownRecord(mine, counts: counts) == mine)
        // A Talk of the user's returned between the script's reply and the read: its record is not this turn's.
        var his = mine
        his.generatedTokens = 12
        #expect(DeviceMindReadout.ownRecord(his, counts: counts) == nil)
        his = mine
        his.firstTokenMs = 233
        #expect(DeviceMindReadout.ownRecord(his, counts: counts) == nil)
        // The learn call (no prefix) is never her turn, and no record is no record.
        var learn = mine
        learn.prefixCount = 0
        #expect(DeviceMindReadout.ownRecord(learn, counts: counts) == nil)
        #expect(DeviceMindReadout.ownRecord(nil, counts: counts) == nil)
    }

    private func record(_ use: MindPrefixUse, compute: MindCompute, metal: Bool?, loadMs: Double?) -> MindTurnRecord {
        MindTurnRecord(prefixCount: 5, prefixUse: use, promptTokens: 1_900, cachedTokens: 1_790, readTokens: 110,
                       generatedTokens: 40, keepMs: 3.5, restoreMs: 0, prefillMs: 180, llamaPrefillMs: 175, firstTokenMs: 210,
                       decodeTokensPerSecond: 22.5, compute: compute, metal: metal, kvBytes: 268_435_456, sideSequence: false,
                       stop: .stopped, loadMs: loadMs)
    }

    @Test func theRecordFillsTheTurn() {
        let r = DeviceMindReadout(record: record(.reused, compute: .gpu, metal: true, loadMs: nil), loadMs: 2400)
        #expect(r.prefix == .reused && r.compute == .gpu && r.metalOn == true)
        #expect(r.loadMs == 2400 && r.keepMs == 3.5 && r.prefillMs == 180 && r.kvBytes == 268_435_456)
        #expect(DeviceMindReadout(record: record(.restored, compute: .cpu, metal: false, loadMs: 900), loadMs: 2400).loadMs == 900)
        #expect(DeviceMindReadout(record: record(.built, compute: .cpu, metal: false, loadMs: nil)).prefix == .built)
        #expect(DeviceMindReadout(record: record(.none, compute: .cpu, metal: false, loadMs: nil)).prefix == DeviceMindReadout.Prefix.none)
        // Asked for the GPU, but llama.cpp put nothing on Metal: the report says Metal off.
        let asked = DeviceMindReadout(record: record(.reused, compute: .gpu, metal: false, loadMs: nil))
        #expect(asked.metalOn == false)
        let turn = DeviceTurn(index: 0, screenMs: 12, flagged: false, firstTokenMs: 300, firstSoundMs: 900, mind: asked)
        let text = DeviceDayReport.text(meta: DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1",
                                                            simulator: false),
                                        script: [turn], day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil)
        for line in ["script.t1.compute=gpu", "script.t1.metal=0", "script.t1.prefix=reused", "script.t1.keep_ms=3.5",
                     "script.t1.prefill_ms=180.0", "script.t1.kv_mb=256"] {
            #expect(text.contains(line + "\n"), "\(line) missing")
        }
    }

    @Test func turnsSavedBeforeTheRecordStillRead() throws {
        let old = #"[{"index":0,"screenMs":12,"flagged":false,"mind":{"compute":"cpu","prefix":"cached","promptTokens":1,"cachedTokens":1,"readTokens":0,"generatedTokens":2,"firstTokenMs":5,"decodeTokensPerSecond":9}}]"#
        let turns = try JSONDecoder().decode([DeviceTurn].self, from: Data(old.utf8))
        #expect(turns.first?.mind?.metal == nil && turns.first?.mind?.metalOn == false)
    }
}
