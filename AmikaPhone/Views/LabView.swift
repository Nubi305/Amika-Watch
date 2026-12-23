// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import Foundation
import Observation
import SwiftUI
import UIKit
import AmikaCore

/// What the iPhone Lab needs from the rest of the app. PhoneModel fills it in (configureLab).
struct PhoneLabPorts {
    var send: @MainActor (LabWire) -> Void = { _ in }
    var client: @MainActor () throws -> BridgeClient = { throw BridgeError.unreachable("no client") }
    var battery: @MainActor () -> (level: Double, charging: Bool)? = { nil }
    /// Asks Amika one typed question through the Bridge and returns her text (shown, never stored or sent on).
    var ask: @MainActor (String) async -> String = { _ in "" }
}

/// The iPhone side of Amika Lab (docs/LAB.md): answers the Watch's pings, adds its Talk marks, runs the digest and
/// battery checks, and builds the one report (summary here, POST /diagnostics, markdown export).
@MainActor
@Observable
final class PhoneLab {
    var ports = PhoneLabPorts()

    private(set) var results: [LabCheck: LabResult] = [:]
    private(set) var status = ""
    private(set) var digestRunning = false
    private(set) var battery: BatteryRun?
    private(set) var finishedRuns: [BatteryRun] = []
    private(set) var talkArmed = false
    private(set) var storedRuns: [LabReport] = []
    private(set) var mcpAnswer: String?
    private(set) var mcpAsking = false
    private(set) var guardRunning = false
    private(set) var guardSummary: String?
    /// What the Watch said it runs, with its last Lab result ("watchOS 26.1"); nil until it sent one.
    private(set) var watchOS: String?
    private var marks: [String: [String: TimeInterval]] = [:]
    private var serverTimings: [String: [String: Double]] = [:]
    private var ticker: Timer?
    private let defaults = UserDefaults.standard

    init() {
        load()
        WakeComparison.shared.publish = { [weak self] rows in rows.forEach { self?.record($0) } }
        LiteVoice.shared.publishLab = { [weak self] result in self?.record(result) }
        ticker = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.sampleBattery() }
        }
        ticker?.tolerance = 3  // 10% (swiftui-pro round 2): the system may batch this wake with others
    }

    private var now: TimeInterval { Date().timeIntervalSince1970 }

    func result(_ check: LabCheck) -> LabResult { results[check] ?? .notMeasured(check) }

    /// Alive Amika (D-27): the frame interval and CPU results of a run (Shared/AliveLabRunner.swift).
    func recordAlive(_ list: [LabResult]) {
        for result in list { record(result) }
    }

    private func record(_ result: LabResult) {
        guard result.status != .notMeasured else { return }
        if let old = results[result.check], old.measuredAt > result.measuredAt { return }
        results[result.check] = result
        save()
    }

    // MARK: - the report

    var report: LabReport {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        return LabReport(runId: reportId, createdAt: ISO8601.string(Date(), timeZone: .current), appVersion: version,
                         phoneOS: "iOS \(UIDevice.current.systemVersion)", watchOS: watchOS,
                         results: LabReport.merged(Array(results.values)))
    }

    /// One id per set of results, so sending the same report twice replaces it on the Bridge.
    private var reportId: String {
        let latest = results.values.map(\.measuredAt).max() ?? 0
        return "lab-\(Int(latest))-\(results.count)"
    }

    func sendReport() async {
        status = "Sending..."
        do {
            let stored = try await ports.client().postDiagnostics(report)
            status = "Sent to the Bridge: \(stored.stored) lines"
            storedRuns = try await ports.client().listDiagnostics().runs
        } catch let error as BridgeError {
            status = error.userMessage
        } catch {
            status = "Not sent"
        }
    }

    // MARK: - Watch messages

    func handle(_ wire: LabWire) {
        switch wire {
        case .ping(let id, let seq, let sentAt):
            ports.send(.pong(id: id, seq: seq, sentAt: sentAt, phoneAt: now))
        case .armTalk(_, let on):
            talkArmed = on
            marks = [:]
            serverTimings = [:]
        case .result(_, let json, let os):
            if let os, !os.isEmpty {
                // The Bridge takes at most 32 of [A-Za-z0-9 ._()-] (bridge/diagnostics.py watch_os).
                watchOS = String(os.filter { $0.isASCII && ($0.isLetter || $0.isNumber || " ._()-".contains($0)) }.prefix(32))
                defaults.set(watchOS, forKey: Keys.watchOS)
            }
            if let result = try? JSONDecoder().decode(LabResult.self, from: json) { record(result) }
        default:
            break
        }
    }

    // MARK: - Talk marks (hooks from PhoneModel; iPhone clock)

    func talkMark(_ id: String, _ name: String) {
        guard talkArmed, marks[id]?[name] == nil else { return }
        marks[id, default: [:]][name] = now
    }

    /// The Bridge's stage timings (Server-Timing) for this turn; sent with the marks.
    func talkServerTiming(_ id: String, _ timing: [String: Double]) {
        guard talkArmed, !timing.isEmpty else { return }
        serverTimings[id] = timing
    }

    /// After her reply went to the Watch: send the four marks back, so the Watch can split the turn into legs.
    func talkRelayed(_ id: String) {
        guard talkArmed, let m = marks.removeValue(forKey: id), let received = m["received"], let sent = m["bridge_sent"],
              let replied = m["bridge_replied"], let replySent = m["reply_sent"] else { return }
        ports.send(.talkMarks(LabTalkPhoneMarks(talkId: id, received: received, bridgeSent: sent, bridgeReplied: replied,
                                                replySent: replySent, serverTiming: serverTimings.removeValue(forKey: id) ?? [:])))
    }

    // MARK: - digest fetch (spec 16.11, 23.2)

    func runDigest(times: Int = 5) async {
        guard !digestRunning else { return }
        digestRunning = true
        var ms: [Double] = []
        var lost = 0
        for i in 0..<times {
            status = "Fetch \(i + 1) of \(times)"
            let clock = ContinuousClock()
            let start = clock.now
            do {
                _ = try await ports.client().digest(device: .phone, forceRefresh: true)
                let elapsed = clock.now - start
                ms.append(Double(elapsed.components.seconds) * 1_000 + Double(elapsed.components.attoseconds) / 1e15)
            } catch {
                lost += 1
            }
        }
        let result = LabResult.timings(.digestFetch, ms, lost: lost, at: now)
        record(result)
        status = result.status == .notMeasured ? "No fetch succeeded - check the Bridge in Settings" : ""
        digestRunning = false
    }

    // MARK: - Crisis guard (D-31, docs/CRISIS.md): screening time and VRAM on the PC

    func runCrisisGuard() async {
        guard !guardRunning else { return }
        guardRunning = true
        guardSummary = nil
        do {
            let test = try await ports.client().crisisSelftest()
            guardSummary = test.summary
            if test.measuresTheGuard { record(test.labResult(at: Date().timeIntervalSince1970)) }
        } catch {
            guardSummary = "No answer - check the Bridge in Settings"
        }
        guardRunning = false
    }

    // MARK: - MCP read-only question

    static let mcpQuestion = "What's my Mac doing?"

    func askPC() async {
        guard !mcpAsking else { return }
        mcpAsking = true
        mcpAnswer = nil
        let answer = await ports.ask(Self.mcpQuestion)
        mcpAnswer = answer.isEmpty ? "No answer - check the Bridge in Settings" : answer
        mcpAsking = false
    }

    /// The user's verdict on her answer. Only the count is kept; her words are not.
    func markPCAnswer(real: Bool) {
        guard mcpAnswer != nil else { return }
        mcpAnswer = nil
        let previous = result(.mcpRead)
        let passed = (previous.value.map(Int.init) ?? 0) + (real ? 1 : 0)
        record(.manual(.mcpRead, passed: passed, tries: previous.samples + 1, at: now))
    }

    // MARK: - battery (iPhone)

    func startBattery(kind: BatteryRunKind, label: String, hours: Double) {
        UIDevice.current.isBatteryMonitoringEnabled = true
        battery = BatteryRun(device: .phone, kind: kind, label: label.isEmpty ? kind.title : label, hours: hours, startedAt: now)
        sampleBattery()
        save()
    }

    func addManualSample(percent: Int) {
        guard var run = battery else { return }
        run.add(BatterySample(at: now, level: Double(percent) / 100, source: .manual))
        battery = run
        publish(run)
    }

    func stopBattery() {
        guard let run = battery else { return }
        battery = nil
        finishedRuns = Array((finishedRuns + [run]).suffix(10))
        publish(run)
    }

    func sampleBattery() {
        guard var run = battery else { return }
        // BatteryRun.step takes a final sample at the end, so a run covers its full hours (AmikaCore LabTests).
        switch run.step(now: now, reading: { ports.battery() }) {
        case .waiting: return
        case .sampled:
            battery = run
            publish(run)
        case .finished:
            battery = run
            stopBattery()
        }
    }

    private func publish(_ run: BatteryRun) {
        // From every run, so the order of baseline and Amika runs does not matter (BatteryRun.results).
        let runs = finishedRuns.filter { $0.id != run.id } + [run]
        for r in BatteryRun.results(runs, device: .phone, at: now) where r.status != .notMeasured { record(r) }
        save()
    }

    // MARK: - persistence

    private enum Keys {
        static let results = "amika.lab.results"
        static let battery = "amika.lab.battery"
        static let runs = "amika.lab.runs"
        static let watchOS = "amika.lab.watch_os"
    }

    private func save() {
        let encoder = JSONEncoder()
        defaults.set(try? encoder.encode(Array(results.values)), forKey: Keys.results)
        defaults.set(try? encoder.encode(battery), forKey: Keys.battery)
        defaults.set(try? encoder.encode(finishedRuns), forKey: Keys.runs)
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = defaults.data(forKey: Keys.results), let list = try? decoder.decode([LabResult].self, from: data) {
            results = Dictionary(list.map { ($0.check, $0) }, uniquingKeysWith: { a, b in a.measuredAt > b.measuredAt ? a : b })
        }
        if let data = defaults.data(forKey: Keys.battery) { battery = try? decoder.decode(BatteryRun.self, from: data) }
        watchOS = defaults.string(forKey: Keys.watchOS)
        if let data = defaults.data(forKey: Keys.runs) { finishedRuns = (try? decoder.decode([BatteryRun].self, from: data)) ?? [] }
    }
}

// MARK: - screen

/// Settings > Debug > Lab on the iPhone: the report, every check of both devices, and the iPhone's own checks.
/// Primary-colour text and no section footers: the accessibility audit fails secondary grey on grouped lists.
struct PhoneLabView: View {
    @Bindable var lab: PhoneLab
    @State private var kind: BatteryRunKind = .amikaIdle
    @State private var label = ""
    @State private var hours = 4.0
    @State private var manualPercent = 80
    /// phone-mind's learn-context switch (MindLearnContext.defaultsKey); PhoneMind reads it at launch.
    @AppStorage(MindLearnContext.defaultsKey) private var learnInOwnContext = MindLearnContext.isOn(
        stored: nil, physicalMemory: ProcessInfo.processInfo.physicalMemory)  // untouched, it shows what this iPhone does

    /// "Title", then "Watch · not measured", then the numbers if measured: one string, one line each.
    static func rowText(_ result: LabResult) -> String {
        var lines = [result.check.title, "\(result.device == .phone ? "iPhone" : "Watch") · \(result.status.label)"]
        if result.status != .notMeasured { lines.append(result.label.map { "\($0): \(result.summary)" } ?? result.summary) }
        return lines.joined(separator: "\n")
    }

    var body: some View {
        let report = lab.report
        List {
            Section(amika: "Report") {
                Text(report.headline).accessibilityIdentifier("labHeadline")
                Text("Counts and timings only. Every check says not measured until a run produces a number.")
                    .font(.footnote)
                // Plain style: the default List button kept a fixed height, and the audit flagged its Dynamic Type.
                Button { Task { await lab.sendReport() } } label: {
                    HStack(spacing: AmikaSpacing.s) {  // not a Label: the audit flagged its text "Text clipped" (run 47009983251)
                        Image(systemName: "paperplane").accessibilityHidden(true)
                        Text("Send report to Bridge").fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                ShareLink(item: report.markdown()) {
                    HStack(spacing: AmikaSpacing.s) {  // not a Label: the audit flagged its text "Text clipped" (run 47009983251)
                        Image(systemName: "square.and.arrow.up").accessibilityHidden(true)
                        Text("Export as markdown").fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                if !lab.status.isEmpty { Text(lab.status).font(.footnote) }
                if !lab.storedRuns.isEmpty { Text("The Bridge holds \(lab.storedRuns.count) reports").font(.footnote) }
            }
            Section(amika: "On this phone") {  // phone-pocket: B6-B10 on the user's phone (docs/LAB.md, "Device day", "Pocket day")
                NavigationLink { DeviceDayView() } label: {
                    Text("Device day: her speed, battery, heat and memory").fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("deviceDayLink")
                // phone-mind's learn-context switch (MindLearnContext): on where the iPhone has the memory; Device day runs
                // it off, then on.
                Toggle(isOn: $learnInOwnContext) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Learn call in its own context (\(MindLearnContext.tokens))").fixedSize(horizontal: false, vertical: true)
                        Text("Takes effect at the next launch").font(.footnote).foregroundStyle(.amikaText)  // palette text: .secondary measured 4.00:1 on white (probe 47614044252)
                    }
                }
                .accessibilityIdentifier("learnContextToggle")
                NavigationLink { PocketLabView() } label: {
                    Text("Pocket day: Talks with the phone in a pocket").fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("pocketLink")
            }
            Section(amika: "Checks") {
                ForEach(report.results) { result in
                    // One Text per row: a single element, so VoiceOver reads it whole and UI tests find it at once.
                    Text(Self.rowText(result)).font(.body)
                        .accessibilityIdentifier("lab.\(result.check.rawValue)")
                }
            }
            Section(amika: "Hourly voice") {
                // Which voice each hour ahead will be heard in (docs/briefs/own-voice.md): never more than the truth.
                Text(HourlyVoiceLabel.labLine(HourlyClipRenderer.shared.voiceSummary()))
                    .font(.footnote).accessibilityIdentifier("labHourlyVoice")
            }
            Section(amika: "Digest fetch") {
                Text(LabCheck.digestFetch.instruction).font(.footnote)
                Button(lab.digestRunning ? "Fetching..." : "Run digest fetch (5 times)") { Task { await lab.runDigest() } }
                    .disabled(lab.digestRunning)
            }
            Section(amika: "Crisis guard") {
                Text(LabCheck.crisisGuard.instruction).font(.footnote)
                if let summary = lab.guardSummary { Text(summary).font(.footnote) }
                Button(lab.guardRunning ? "Screening..." : "Run guard selftest") { Task { await lab.runCrisisGuard() } }
                    .disabled(lab.guardRunning)
            }
            Section(amika: "Ask her about your Mac") {
                Text(LabCheck.mcpRead.instruction).font(.footnote)
                if let answer = lab.mcpAnswer {
                    Text(answer)
                    Button("Real") { lab.markPCAnswer(real: true) }
                    Button("Invented") { lab.markPCAnswer(real: false) }
                } else {
                    Button(lab.mcpAsking ? "Asking..." : "Ask \"\(PhoneLab.mcpQuestion)\"") { Task { await lab.askPC() } }
                        .disabled(lab.mcpAsking)
                }
            }
            Section(amika: "Alive Amika") {
                Text(LabCheck.aliveFramePhone.instruction).font(.footnote)
                AliveLabRunner(device: .phone, size: 200) { lab.recordAlive($0) }
            }
            Section(amika: "Wake word: false wakes") {
                Text(LabCheck.wakeFalseAnalyzer.instruction).font(.footnote)
                let comparison = WakeComparison.shared
                Text("\(comparison.tally.snippets) snippets: SpeechAnalyzer \(comparison.tally.analyzerWakes), "
                     + "SFSpeechRecognizer \(comparison.tally.sfSpeechWakes)")
                    .accessibilityIdentifier("lab.wakeTally")
                if comparison.running {
                    Button("Stop comparing", role: .destructive) { comparison.stop() }
                } else {
                    Button("Start comparing") { comparison.start() }
                }
            }
            Section(amika: "iPhone battery") {
                Text(LabCheck.batteryPhone.instruction).font(.footnote)
                if let run = lab.battery {
                    Text("\(run.label): \(run.samples.count) samples")
                    Stepper("From Settings > Battery: \(manualPercent)%", value: $manualPercent, in: 1...100)
                    Button("Add reading") { lab.addManualSample(percent: manualPercent) }
                    Button("Stop run", role: .destructive) { lab.stopBattery() }
                } else {
                    Picker("Kind", selection: $kind) {
                        ForEach(BatteryRunKind.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    TextField("Label, e.g. Always Listening on", text: $label)
                    Stepper("\(Int(hours)) hours", value: $hours, in: 1...12)
                    Button("Start battery run") { lab.startBattery(kind: kind, label: label, hours: hours) }
                }
            }
            Section(amika: "Watch checks") {
                Text("Run them on the Watch: Settings > Debug > Lab. Their results arrive here.").font(.footnote)
                Text(lab.talkArmed ? "Talk timing is on (the Watch turned it on)" : "Talk timing is off").font(.footnote)
            }
        }
        .headerProminence(.increased)
        .navigationTitle("Lab")
        // Inline, as iOS Settings' own pushed screens: a large title collapsed while Apple's audit scrolled the page,
        // every row moved up 52 pt mid-audit, and three rows failed contrast (lead run 47537418155, both tries).
        .navigationBarTitleDisplayMode(.inline)
        // Nothing sits under the tab bar's glass: the audit judged rows behind it as low contrast.
        .toolbar(.hidden, for: .tabBar)
    }
}

