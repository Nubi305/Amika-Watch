// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import Foundation
import Observation
import SwiftUI
import WatchKit
import AmikaCore

/// What the Watch Lab needs from the rest of the app. WatchViewModel fills it in (configureLab); UI tests keep the no-ops.
struct WatchLabPorts {
    /// sendMessage now; false when the iPhone is not reachable.
    var send: @MainActor (LabWire) -> Bool = { _ in false }
    /// transferUserInfo: queued, arrives even if the iPhone app is closed.
    var transfer: @MainActor (LabWire) -> Void = { _ in }
    var playPCM: @MainActor (Data) -> Void = { _ in }
    var speak: @MainActor (String) -> Void = { _ in }
    var haptic: @MainActor (HapticKind) -> Void = { _ in }
    var record: @MainActor (TimeInterval) async -> Data = { _ in Data() }
    var look: @MainActor () -> Void = {}
    var battery: @MainActor () -> (level: Double, charging: Bool)? = { nil }
    var reachable: @MainActor () -> Bool = { false }
    /// The last WatchConnectivity error code a ping got, if any (for the CI self-test line).
    var lastErrorCode: @MainActor () -> Int? = { nil }
    /// The speech gate's counts and timings (AlwaysListeningEngine); nil in UI tests.
    var gateStats: @MainActor () -> SpeechGateStats? = { nil }
    var resetGate: @MainActor () -> Void = {}
}

/// The Watch side of Amika Lab (docs/LAB.md). Every number comes from a real run; until then "not measured".
@MainActor
@Observable
final class WatchLab {
    var ports = WatchLabPorts()
    /// Set by the Always Listening piece when its detector is in the build. Without it the 20-try test is not offered.
    var wakeDetectorAvailable = false

    private(set) var results: [LabCheck: LabResult] = [:]
    private(set) var status = ""

    // speaker
    private(set) var speakerWaiting = false
    // mic
    private(set) var micBusy = false
    // haptics
    private(set) var hapticIndex: Int?
    private var hapticsFelt = 0
    // round trip
    private(set) var pingProgress: Int?
    private(set) var pings: [LabPingSample] = []
    private var pongs: [Int: LabPingSample] = [:]
    private var pingRun = UUID().uuidString
    // talk
    private(set) var talkArmed = false
    private var watchMarks: [String: LabTalkWatchMarks] = [:]
    private var phoneMarks: [String: LabTalkPhoneMarks] = [:]
    private(set) var talkTurns = 0
    /// watch-link step 5: every Talk turn, armed or not (numbers only).
    private(set) var turnLog = WatchTurnLog()
    // look
    private(set) var lookTries = 0
    private var lookStartedAt: TimeInterval?
    private var lookTimes: [Double] = []
    private var lookLost = 0
    // battery
    private(set) var battery: BatteryRun?
    private(set) var finishedRuns: [BatteryRun] = []
    // wake word
    private(set) var wake = WakeWordTally()
    // watch-real: the Watch audio path (mic faults, tap to live mic, the session's holds), this launch only
    private(set) var audio = WatchAudioTally()

    private var ticker: Timer?
    private let defaults = UserDefaults.standard

    init() {
        load()
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        ticker?.tolerance = 0.1  // 10% (swiftui-pro round 2): the system may batch this wake with others
    }

    func result(_ check: LabCheck) -> LabResult { results[check] ?? .notMeasured(check) }

    private var now: TimeInterval { Date().timeIntervalSince1970 }

    private func record(_ result: LabResult) {
        results[result.check] = result
        save()
        // The iPhone builds the report; queued so it arrives even if its app is closed now.
        if result.status != .notMeasured, let json = try? JSONEncoder().encode(result) {
            ports.transfer(.result(id: UUID().uuidString, json: json, watchOS: "watchOS \(WKInterfaceDevice.current().systemVersion)"))
        }
    }

    // MARK: - speaker

    func startSpeaker() {
        speakerWaiting = true
        ports.playPCM(LabAudioLevel.tone())
        ports.speak("This is Amika's speaker test. If you can hear me on your wrist, tap I heard it.")
    }

    func speakerAnswer(heard: Bool) {
        speakerWaiting = false
        let previous = result(.speaker)
        let passed = (previous.value.map(Int.init) ?? 0) + (heard ? 1 : 0)
        record(.manual(.speaker, passed: passed, tries: previous.samples + 1, at: now))
    }

    // MARK: - mic loopback

    func startMic() async {
        guard !micBusy else { return }
        micBusy = true
        status = "Recording 3 s - say \"Hello Amika\""
        let pcm = await ports.record(3)
        let result = LabAudioLevel.result(pcm, at: now)
        record(result)
        status = result.status == .notMeasured ? "No audio recorded - is the mic allowed?" : "Playing it back"
        if !pcm.isEmpty { ports.playPCM(pcm) }
        micBusy = false
    }

    // MARK: - haptics (spec 19.2)

    var currentHaptic: String? { hapticIndex.map { LabHaptics.patterns[$0].name } }

    func startHaptics() {
        hapticsFelt = 0
        hapticIndex = 0
        ports.haptic(LabHaptics.patterns[0].kind)
    }

    func replayHaptic() {
        if let i = hapticIndex { ports.haptic(LabHaptics.patterns[i].kind) }
    }

    func hapticAnswer(felt: Bool) {
        guard let i = hapticIndex else { return }
        if felt { hapticsFelt += 1 }
        let next = i + 1
        if next < LabHaptics.patterns.count {
            hapticIndex = next
            ports.haptic(LabHaptics.patterns[next].kind)
        } else {
            hapticIndex = nil
            record(.manual(.haptics, passed: hapticsFelt, tries: LabHaptics.patterns.count, at: now))
        }
    }

    // MARK: - WatchConnectivity round trip

    func runPings(count: Int = LabRoundTrip.pingCount, timeout: TimeInterval = LabRoundTrip.timeout) async {
        guard pingProgress == nil else { return }
        pingRun = UUID().uuidString
        pongs = [:]
        var collected: [LabPingSample] = []
        for seq in 0..<count {
            pingProgress = seq
            let sentAt = now
            guard ports.send(.ping(id: pingRun, seq: seq, sentAt: sentAt)) else {
                try? await Task.sleep(for: .milliseconds(50))
                continue
            }
            let deadline = sentAt + timeout
            while pongs[seq] == nil && now < deadline {
                try? await Task.sleep(for: .milliseconds(5))
            }
            if let sample = pongs[seq] { collected.append(sample) }
        }
        pingProgress = nil
        pings = collected
        saveClock(collected)
        if count == LabRoundTrip.pingCount { record(LabRoundTrip.result(collected, sent: count, at: now)) }
        status = collected.isEmpty ? "No pongs - is the iPhone app open?" : ""
    }

    /// CI's paired-simulator check (.github/workflows/ci.yml, launch argument -AmikaLabWCSelfTest): waits for the
    /// iPhone app, sends `count` pings and prints one line the CI step reads. Counts and milliseconds only.
    func selfTestWC(count: Int = 20) async {
        let started = now
        while !ports.reachable() && now - started < 120 { try? await Task.sleep(for: .milliseconds(250)) }
        let reachableAfter = Int((now - started) * 1_000)
        // 10 s per ping here: a simulator's first messages can be slow, and this check asks "does it work", not "how fast".
        await runPings(count: count, timeout: 10)
        let stats = LabStats(pings.map(\.roundTripMs))
        let line = "AMIKA-LAB-WC reachable=\(ports.reachable()) wait_ms=\(reachableAfter) sent=\(count) received=\(pings.count) "
            + "p50_ms=\(Int(stats?.p50 ?? -1)) max_ms=\(Int(stats?.max ?? -1)) wc_error=\(ports.lastErrorCode().map(String.init) ?? "none")\n"
        FileHandle.standardOutput.write(Data(line.utf8))
    }

    // MARK: - Talk timing

    func armTalk(_ on: Bool) async {
        talkArmed = on
        _ = ports.send(.armTalk(id: UUID().uuidString, on: on))
        // The legs that cross devices need a fresh clock offset: measure it every time Talk timing is turned on,
        // so an old offset (clocks drift) is never reused.
        if on { await runPings(count: 10) }
    }

    /// Hooks from WatchViewModel (Talk). Only the first call per turn counts.
    func talkRecordEnded(_ id: String) {
        turnLog.started(id, at: now)
        guard talkArmed, !id.isEmpty else { return }
        var m = watchMarks[id] ?? LabTalkWatchMarks(talkId: id)
        if m.recordEnd == nil { m.recordEnd = now }
        watchMarks[id] = m
    }

    func talkAudioArrived(_ id: String) {
        guard talkArmed, var m = watchMarks[id], m.firstAudio == nil else { return }
        m.firstAudio = now
        watchMarks[id] = m
    }

    func talkPlaybackStarted(_ id: String) {
        if turnLog.sounded(id, at: now) { publishTurns() }
        guard talkArmed, var m = watchMarks[id], m.playbackStart == nil else { return }
        m.playbackStart = now
        watchMarks[id] = m
        updateTalk()
    }

    /// watch-link step 5: her reply for the turn ended with no sound (text only).
    func talkAnsweredSilently(_ id: String) {
        if turnLog.answeredSilently(id) { publishTurns() }
    }

    /// watch-link step 5: the turn failed with no reply.
    func talkUnanswered(_ id: String) {
        if turnLog.unanswered(id) { publishTurns() }
    }

    /// watch-link step 5: the Watch heard nothing, so no question was asked.
    func talkWithdrawn(_ id: String) { turnLog.withdrawn(id) }

    private func publishTurns() {
        for result in turnLog.results(at: now) where result.status != .notMeasured { record(result) }
    }

    private func updateTalk() {
        let offset = clockOffset
        let turns = watchMarks.values.filter { $0.playbackStart != nil }
            .map { LabTalkTurn(watch: $0, phone: phoneMarks[$0.talkId], offset: offset) }
        talkTurns = turns.count
        guard !turns.isEmpty else { return }
        for result in LabTalkTurn.results(turns, at: now) where result.status != .notMeasured { record(result) }
    }

    // MARK: - Look

    func startLook() {
        guard lookStartedAt == nil else { return }
        lookTries += 1
        lookStartedAt = now
        ports.look()
    }

    /// Hook from WatchViewModel when her Look answer (or its failure) arrives.
    func lookAnswered(ok: Bool) {
        guard let started = lookStartedAt else { return }
        lookStartedAt = nil
        if ok { lookTimes.append((now - started) * 1_000) } else { lookLost += 1 }
        record(.timings(.lookEndToEnd, lookTimes, lost: lookLost, at: now))
    }

    // MARK: - battery

    func startBattery(kind: BatteryRunKind, label: String, hours: Double) {
        battery = BatteryRun(device: .watch, kind: kind, label: label.isEmpty ? kind.title : label, hours: hours, startedAt: now)
        sampleBattery()
        save()
    }

    func addManualSample(percent: Int) {
        guard var run = battery else { return }
        run.add(BatterySample(at: now, level: Double(percent) / 100, source: .manual))
        battery = run
        save()
        publishBattery(run)
    }

    func stopBattery() {
        guard let run = battery else { return }
        battery = nil
        finishedRuns.append(run)
        finishedRuns = Array(finishedRuns.suffix(10))
        publishBattery(run)
        save()
    }

    private func sampleBattery() {
        guard var run = battery else { return }
        // BatteryRun.step takes a final sample at the end, so an 8 h run covers 8 h (tested in AmikaCore LabTests).
        switch run.step(now: now, reading: { ports.battery() }) {
        case .waiting: return
        case .sampled:
            battery = run
            save()
            publishBattery(run)
        case .finished:
            battery = run
            stopBattery()
        }
    }

    private func publishBattery(_ run: BatteryRun) {
        // From every run, so the order of baseline and Amika runs does not matter (BatteryRun.results).
        let runs = finishedRuns.filter { $0.id != run.id } + [run]
        for r in BatteryRun.results(runs, device: .watch, at: now) where r.status != .notMeasured { record(r) }
        // Voice at :00 (docs/VOICE.md): a Companion Mode run is its own number.
        let companion = VoiceLab.companionBatteryResult(runs, at: now)
        if companion.status != .notMeasured { record(companion) }
    }

    /// Voice at :00 (docs/VOICE.md): HourVoice recorded an hour (her audio start, or a lost hour).
    func voiceSamplesChanged(_ samples: [VoiceAtHourSample]) {
        let result = VoiceLab.spokeAtHourResult(samples, at: now)
        if result.status != .notMeasured, result != results[.voiceAtHour] { record(result) }
    }

    // MARK: - wake word (counts only; the detector is Always Listening's)

    // MARK: - watch-real: the Watch audio path (docs/LAB.md, the device script)

    /// Hooks from WatchViewModel. In memory only: the person reads the lines out from the Lab screen.
    func micFault(_ fault: MicFault) { audio.fault(fault) }

    func micStarted(afterMs ms: Int, file: Bool = false) {
        audio.micStarted(afterMs: ms)
        audio.micPath(file: file)
    }

    func firstBuffer(afterMs ms: Int) { audio.firstBuffer(afterMs: ms) }

    func micStalled() { audio.stalled() }

    func firstActivation(ms: Int) { audio.activation(ms: ms) }

    func session(activations: Int, deactivations: Int, turnsEnded: Int) {
        audio.session(activations: activations, deactivations: deactivations, turnsEnded: turnsEnded)
    }

    func startWakeTry() { _ = wake.startTry(now: now) }

    /// Called by the wake-word detector when it fires.
    func wakeDetected() {
        wake.wake(now: now)
        publishWake()
    }

    func markFalseWake() {
        wake.markFalseWake()
        publishWake()
    }

    private func publishWake() {
        for r in wake.results(at: now) where r.status != .notMeasured { record(r) }
        save()
    }

    /// Alive Amika (D-27): the frame interval and CPU results of a run (Shared/AliveLabRunner.swift).
    func recordAlive(_ list: [LabResult]) {
        for result in list { record(result) }
    }

    // MARK: - speech gate (snippets per hour with and without it, time per chunk)

    /// What the gate has counted since the last reset; nil when there is no listening engine (UI tests).
    var gateStats: SpeechGateStats? { ports.gateStats() }

    /// Records the four speech-gate results from what Always Listening has counted. Each stays "not measured"
    /// until there is something to measure (a minute of listening; a chunk the model checked).
    func saveGate() {
        guard let stats = ports.gateStats() else {
            status = "No listening engine: not measured."
            return
        }
        for result in stats.labResults(at: now) where result.status != .notMeasured { record(result) }
        status = stats.listeningSeconds < 60 ? "Listen for at least a minute first." : "Saved."
    }

    func resetGate() {
        ports.resetGate()
        status = "Counts reset."
    }

    // MARK: - incoming

    func handle(_ wire: LabWire) {
        switch wire {
        case .pong(let id, let seq, let sentAt, let phoneAt) where id == pingRun:
            pongs[seq] = LabPingSample(sentAt: sentAt, phoneAt: phoneAt, receivedAt: now)
        case .talkMarks(let marks):
            guard talkArmed else { return }
            phoneMarks[marks.talkId] = marks
            updateTalk()
        default:
            break
        }
    }

    private func tick() {
        if let started = lookStartedAt, now - started > 15 { lookAnswered(ok: false) }
        // On a copy, written back only on a change (swiftui-pro round 2): an @Observable write re-renders the Lab's readers
        // even when equal, and this runs every second for the life of the app.
        var next = wake
        next.tick(now: now)
        if next != wake {
            wake = next
            publishWake()
        }
        sampleBattery()
        var log = turnLog  // a copy, as above: written back only when a turn ran out of time
        if log.expire(now: now) {
            turnLog = log
            publishTurns()
        }
    }

    // MARK: - persistence (results and battery runs survive the app being closed)

    private var clockOffset: TimeInterval? {
        defaults.object(forKey: Keys.offset) as? Double
    }

    private func saveClock(_ samples: [LabPingSample]) {
        // No pongs: forget the old offset rather than reuse it (the cross-device legs then stay not measured).
        if let clock = LabClock.phoneMinusWatch(samples) { defaults.set(clock.offset, forKey: Keys.offset) }
        else { defaults.removeObject(forKey: Keys.offset) }
    }

    private enum Keys {
        static let results = "amika.lab.results"
        static let battery = "amika.lab.battery"
        static let runs = "amika.lab.runs"
        static let wake = "amika.lab.wake"
        static let offset = "amika.lab.offset"
    }

    private func save() {
        let encoder = JSONEncoder()
        defaults.set(try? encoder.encode(Array(results.values)), forKey: Keys.results)
        defaults.set(try? encoder.encode(battery), forKey: Keys.battery)
        defaults.set(try? encoder.encode(finishedRuns), forKey: Keys.runs)
        defaults.set(try? encoder.encode(wake), forKey: Keys.wake)
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = defaults.data(forKey: Keys.results), let list = try? decoder.decode([LabResult].self, from: data) {
            results = Dictionary(list.map { ($0.check, $0) }, uniquingKeysWith: { a, b in a.measuredAt > b.measuredAt ? a : b })
        }
        if let data = defaults.data(forKey: Keys.battery) { battery = try? decoder.decode(BatteryRun.self, from: data) }
        if let data = defaults.data(forKey: Keys.runs) { finishedRuns = (try? decoder.decode([BatteryRun].self, from: data)) ?? [] }
        if let data = defaults.data(forKey: Keys.wake) { wake = (try? decoder.decode(WakeWordTally.self, from: data)) ?? WakeWordTally() }
    }
}

// MARK: - screens

/// Debug > Lab on the Watch: every check of the Lab, with its result or "not measured".
struct WatchLabView: View {
    @Bindable var lab: WatchLab

    // A plain stack, not a List: every row exists at once (VoiceOver and UI tests reach rows off screen too).
    var body: some View {
        ScrollView {
          VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {  // watch-real: the device script reads these (docs/LAB.md)
                Text("Watch audio").font(.footnote.weight(.semibold))
                ForEach(lab.audio.lines, id: \.self) { Text($0).font(.caption2) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("lab.watchAudio")
            NavigationLink { WatchScreenLabView() } label: {  // watch-alone step 1: measured on the Watch alone, not a LabCheck
                VStack(alignment: .leading, spacing: 2) {
                    Text("Crisis screen").font(.footnote.weight(.semibold))
                    Text("Speed, memory and battery on this Watch").font(.caption2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("lab.watchScreen")
            ForEach(LabCheck.allCases, id: \.self) { check in
                if check.device == .watch {
                    NavigationLink { WatchLabCheckView(lab: lab, check: check) } label: {
                        WatchLabRow(result: lab.result(check)).frame(maxWidth: .infinity, alignment: .leading)
                    }
                        .accessibilityIdentifier("lab.\(check.rawValue)")
                } else {
                    WatchLabRow(result: lab.result(check), note: "Runs on iPhone")
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("lab.\(check.rawValue)")
                }
            }
          }
        }
        .navigationTitle("Lab")
    }
}

struct WatchLabRow: View {
    let result: LabResult
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(result.check.title).font(.footnote.weight(.semibold))
            Text(note ?? result.summary).font(.caption2)
            if result.status != .notMeasured {
                Text(result.status.label).font(.caption2).foregroundStyle(result.status == .fail ? Color.red : Color.green)
            }
        }
    }
}

/// One check: its instruction, its controls, its result.
struct WatchLabCheckView: View {
    @Bindable var lab: WatchLab
    let check: LabCheck
    @State private var label = ""
    @State private var hours = 4.0
    @State private var kind: BatteryRunKind = .amikaIdle
    @State private var manualPercent = 80

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(check.instruction).font(.footnote)
                controls
                if !lab.status.isEmpty { Text(lab.status).font(.caption2).foregroundStyle(.yellow) }
                WatchLabRow(result: lab.result(check))
                if let budget = check.budget {
                    Text("Budget: \(budget.what) (spec \(budget.source))").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(4)
        }
        .navigationTitle(check.title)
    }

    @ViewBuilder private var controls: some View {
        switch check {
        case .speaker:
            if lab.speakerWaiting {
                Button("I heard it") { lab.speakerAnswer(heard: true) }
                Button("I didn't") { lab.speakerAnswer(heard: false) }
            } else {
                Button("Play test") { lab.startSpeaker() }
            }
        case .micLevel:
            Button(lab.micBusy ? "Recording..." : "Start") { Task { await lab.startMic() } }.disabled(lab.micBusy)
        case .haptics:
            if let name = lab.currentHaptic {
                Text(name).font(.footnote.weight(.semibold))
                Button("Felt it") { lab.hapticAnswer(felt: true) }
                Button("Not felt") { lab.hapticAnswer(felt: false) }
                Button("Play again") { lab.replayHaptic() }
            } else {
                Button("Start") { lab.startHaptics() }
            }
        case .wcRoundTrip:
            if let p = lab.pingProgress {
                ProgressView(value: Double(p), total: Double(LabRoundTrip.pingCount))
            } else {
                Button("Send 100 pings") { Task { await lab.runPings() } }
            }
        case .talkWatchToPhone, .talkPhoneWait, .talkBridge, .talkSTT, .talkBrain, .talkTTS, .talkPhoneToWatch,
             .talkPlaybackStart, .talkTotal:
            Toggle("Talk timing", isOn: Binding(get: { lab.talkArmed }, set: { on in Task { await lab.armTalk(on) } }))
            Text("\(lab.talkTurns) turns timed").font(.caption2)
        case .talkFirstSound, .talkAnswered:
            if lab.turnLog.turns.isEmpty { Text("No Talk turns yet").font(.caption2) }
            ForEach(Array(lab.turnLog.lines.enumerated()), id: \.offset) { Text($0.element).font(.caption2) }
        case .lookEndToEnd:
            Button("Look (\(lab.lookTries) done)") { lab.startLook() }
        case .batteryWatch, .batteryWatchExtra4h, .batteryWatch8h:
            batteryControls
        case .wakeWordTest:
            if lab.wakeDetectorAvailable {
                Text("Try \(lab.wake.trial) of \(WakeWordTally.tries) · \(lab.wake.hits) heard").font(.caption2)
                Button(lab.wake.windowOpenedAt == nil ? "Next try" : "Say it now...") { lab.startWakeTry() }
                    .disabled(lab.wake.windowOpenedAt != nil || lab.wake.testFinished)
                Text("Needs Always Listening on.").font(.caption2)
            } else {
                Text("Wake-word detector not set up: not measured.").font(.caption2)
            }
        case .wakeFalse:
            if lab.wakeDetectorAvailable {
                Button("She woke by mistake") { lab.markFalseWake() }
            } else {
                Text("Wake-word detector not set up: nothing to count.").font(.caption2)
            }
        case .voiceAtHour:
            Text("Recorded by itself each hour Companion Mode or the smart alarm speaks (Settings > Amika at :00).").font(.caption2)
        case .batteryCompanion:
            batteryControls
        case .aliveFrameWatch, .aliveCPUWatch:
            AliveLabRunner(device: .watch, size: 90) { lab.recordAlive($0) }
        case .snippetsPerHourUngated, .snippetsPerHourGated, .speechGateChunkMs, .speechGateCpuMs:
            if let stats = lab.gateStats {
                Text("\(Int(stats.listeningSeconds / 60)) min listening · \(stats.snippetsPassed) of \(stats.snippetsHeard) snippets kept · \(stats.chunkWallMs.count) chunks timed")
                    .font(.caption2)
            } else {
                Text("No listening engine in this run: not measured.").font(.caption2)
            }
            Button("Save") { lab.saveGate() }
            Button("Reset counts", role: .destructive) { lab.resetGate() }
        default:
            Text("Runs on iPhone").font(.caption2)
        }
    }

    @ViewBuilder private var batteryControls: some View {
        if let run = lab.battery {
            Text("\(run.label): \(run.samples.count) samples").font(.caption2)
            Stepper("From Settings: \(manualPercent)%", value: $manualPercent, in: 1...100)
            Button("Add reading") { lab.addManualSample(percent: manualPercent) }
            Button("Stop run", role: .destructive) { lab.stopBattery() }
        } else {
            Picker("Kind", selection: $kind) {
                ForEach(BatteryRunKind.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            TextField("Label", text: $label)
            Stepper("\(Int(hours)) h", value: $hours, in: 1...12)
            Button("Start run") { lab.startBattery(kind: kind, label: label, hours: hours) }
        }
    }
}
