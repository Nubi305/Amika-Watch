// Written on Linux (docs/DECISIONS.md D-07); compiled and UI-tested by the macOS CI.
// ways-in steps 2 and 3 (docs/briefs/ways-in.md): one tap on the wrist does an errand. The control (ErrandControl, in
// the complication extension), Home's Errand row, or Double Tap on the Errand screen starts a recording; it stops by
// itself when they go quiet (AmikaCore ErrandSilenceStop) or at a tap. The recording waits on the Watch (ErrandOutbox,
// its file in Caches, out of backups) until the iPhone has answered for it, and goes over WatchConnectivity as a file
// (transferFile: queued by the system, sent when the iPhone is near, and it wakes the iPhone app). The iPhone runs it
// through its one door and sends back where it stands, one line and the choices; the Watch shows the stage and plays
// done, needs you or failed, three haptics that differ. A flagged errand shows the crisis card, never her words.
// Privacy: this is the one path that writes their voice to disk, so it is off until they turn it on here, with one
// sentence of what it keeps and for how long (PRIVACY.md); each file is deleted when the iPhone answers for it, after
// a day unsent (ErrandOutbox.maxAge), and by Delete All. NOT MEASURED: the haptics' feel, transferFile's delivery with the iPhone away and back, the iPhone app
// woken in the background, on real devices (docs/LAB.md, ways-in).
import AVFoundation
import Foundation
import Observation
import SwiftUI
import WatchConnectivity
import WatchKit
import AmikaCore

@MainActor
@Observable
final class ErrandStore {
    static let shared = ErrandStore()
    static let enabledKey = "amika.errands.on"
    private static let outboxKey = "amika.errandOutbox"

    /// Their yes to keeping a recording on the Watch until the iPhone has it.
    private(set) var enabled: Bool
    private(set) var outbox: ErrandOutbox
    /// The errand on screen: its stage, her one line, the choices, and whether the crisis card shows.
    private(set) var stage: ErrandStage?
    private(set) var line = ""
    private(set) var choices: [ErrandChoice] = []
    private(set) var careNotice: CareNotice?
    var care: Bool { careNotice?.showsCard == true }
    private(set) var current: String?
    /// The oldest recording was dropped to make room (said once on the Errand screen).
    private(set) var droppedOldest = false
    /// Recordings deleted unsent at ErrandOutbox.maxAge (review-53 MUST 2), said on the Errand screen.
    private(set) var expiredLine: String?
    /// When the choices on screen came: past ErrandChoices.freshFor a tap sends nothing.
    private var choicesAt: Date?

    private var recorder: AVAudioRecorder?
    private var recording: (id: String, url: URL, started: Date)?
    private var meter: Task<Void, Never>?
    private let defaults: UserDefaults
    private let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = defaults.bool(forKey: Self.enabledKey) || ProcessInfo.processInfo.arguments.contains("-AmikaUITestErrandsOn")
        if let data = defaults.data(forKey: Self.outboxKey), let saved = try? JSONDecoder().decode(ErrandOutbox.self, from: data) {
            outbox = saved
        } else {
            outbox = ErrandOutbox()
        }
        expireOld()
    }

    /// Deletes every recording past ErrandOutbox.maxAge, unsent: at launch and each time the Errand screen shows.
    func expireOld(now: Date = Date()) {
        let old = outbox.expire(now: now)
        guard !old.isEmpty else { return }
        for capture in old { ErrandFiles.delete(capture) }
        persist()
        expiredLine = ErrandOutbox.expiredLine(old.count)
    }

    static let consentLine = "Errands keep your recording on this Watch until your iPhone has it, a day at most, then delete it."

    func turnOn() {
        enabled = true
        defaults.set(true, forKey: Self.enabledKey)
    }

    /// The off switch (re-review SHOULD 4): no more errands, and every recording still waiting is deleted, unsent.
    func turnOff() {
        stopAndDeleteAll()
        enabled = false
        defaults.set(false, forKey: Self.enabledKey)
    }

    static let offLine = "Turning errands off deletes any recording still waiting on this Watch."

    var isRecording: Bool { recording != nil }

    // MARK: Recording

    /// A tap on the Errand button: starts listening, or stops and sends what was said.
    func tap() {
        guard enabled else { return }
        if recording != nil { finish(heard: true) } else { start() }
    }

    private func start() {
        if uiTest { return showUITestErrand() }
        let id = UUID().uuidString
        let url = ErrandFiles.url(ErrandCapture(id: id, createdAt: Date(), seconds: 0, sampleRate: 16_000).fileName)
        show(.listening, id: id)
        AudioSessionDriver.shared.acquire(.talk, done: { [weak self] error in
            guard let self else { return }
            guard error == nil, self.current == id else {
                AudioSessionDriver.shared.release(.talk)
                if self.current == id { self.settle(ErrandResultPush(id: id, stage: .blocked, outcome: .failed, line: ErrandRouting.heardNothing, timestamp: 0)) }
                return
            }
            self.beginRecorder(id: id, url: url)
        })
    }

    private func beginRecorder(id: String, url: URL) {
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: Double(AudioFormat.uploadSampleRate),
                                       AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
                                       AVLinearPCMIsBigEndianKey: false]
        guard let recorder = try? AVAudioRecorder(url: url, settings: settings) else {
            AudioSessionDriver.shared.release(.talk)
            return settle(ErrandResultPush(id: id, stage: .blocked, outcome: .failed, line: ErrandRouting.heardNothing, timestamp: 0))
        }
        recorder.isMeteringEnabled = true
        guard recorder.record() else {
            AudioSessionDriver.shared.release(.talk)
            return settle(ErrandResultPush(id: id, stage: .blocked, outcome: .failed, line: ErrandRouting.heardNothing, timestamp: 0))
        }
        self.recorder = recorder
        recording = (id, url, Date())
        Haptics.play(.click)
        meter = Task { @MainActor [weak self] in
            var stop = ErrandSilenceStop()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard let self, let recorder = self.recorder, let started = self.recording?.started else { return }
                recorder.updateMeters()
                let verdict = stop.add(level: Double(recorder.averagePower(forChannel: 0)), elapsed: Date().timeIntervalSince(started))
                if case .stop(let heard) = verdict { self.finish(heard: heard); return }
            }
        }
    }

    /// The recording ends: kept and sent when it holds speech, deleted when not.
    private func finish(heard: Bool) {
        meter?.cancel()
        meter = nil
        guard let (id, url, started) = recording else { return }
        let seconds = recorder?.currentTime ?? Date().timeIntervalSince(started)
        recorder?.stop()
        recorder = nil
        recording = nil
        AudioSessionDriver.shared.release(.talk)
        let capture = ErrandCapture(id: id, createdAt: started, seconds: seconds, sampleRate: Double(AudioFormat.uploadSampleRate))
        guard heard, capture.holdsSpeech else {
            try? FileManager.default.removeItem(at: url)
            return settle(ErrandResultPush(id: id, stage: .blocked, outcome: .failed, line: ErrandRouting.heardNothing, timestamp: 0))
        }
        if let dropped = outbox.add(capture) {
            ErrandFiles.delete(dropped)
            droppedOldest = true
        }
        persist()
        send([capture])
        show(reachable ? .thinking : .waiting, id: id)
    }

    // MARK: The iPhone

    private var reachable: Bool { WCSession.isSupported() && WCSession.default.isReachable }

    /// Hands every waiting recording not already in the system's queue to WatchConnectivity again (after a relaunch, or
    /// when the iPhone comes back).
    func resendWaiting() {
        expireOld()
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        let queued = Set(WCSession.default.outstandingFileTransfers.compactMap { $0.file.metadata?["id"] as? String })
        send(outbox.pending.filter { !queued.contains($0.id) })
    }

    private func send(_ captures: [ErrandCapture]) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        for capture in captures {
            let url = ErrandFiles.url(capture.fileName)
            guard FileManager.default.fileExists(atPath: url.path) else { outbox.settle(capture.id); continue }
            WCSession.default.transferFile(url, metadata: capture.metadata)
        }
        persist()
    }

    /// The iPhone's word on an errand: a stage on the way, or how it ended.
    func received(_ push: ErrandResultPush) {
        guard push.stage.settled else {
            if current == push.id { stage = push.stage }
            return
        }
        settle(push)
    }

    private func settle(_ push: ErrandResultPush) {
        let waited = outbox.settle(push.id)
        if let waited { ErrandFiles.delete(waited) }
        persist()
        // A result sent again for an errand already answered and no longer on screen: its copy is gone, nothing shows.
        guard waited != nil || current == push.id || current == nil || push.care else { return }
        show(push.stage, id: push.id)
        line = push.line
        choices = push.choices
        let arrived = Date().timeIntervalSince1970  // re-review SHOULD 6: timed from when the iPhone asked
        choicesAt = push.choices.isEmpty ? nil : Date(timeIntervalSince1970: ErrandChoices.askedAt(pushed: push.timestamp, arrived: arrived))
        careNotice = push.careNotice
        if let notice = push.careNotice { WristCardStore.shared.after(.flagged(notice)) }  // Home and Talk keep its card
        Haptics.play(push.care ? .alert : (push.outcome ?? .failed).haptic.kind)
    }

    /// A numbered choice tapped: their answer as a typed turn, through the iPhone's one door.
    func choose(_ choice: ErrandChoice, model: WatchViewModel) {
        choices = []
        // A question the hands no longer wait for (review-53): its answer would reach whatever waits now.
        guard let choicesAt, Date().timeIntervalSince(choicesAt) <= ErrandChoices.freshFor else {
            line = ErrandChoices.stale
            return
        }
        self.choicesAt = nil
        // re-review SHOULD 7: the screen settles at once; her answer comes as any typed turn's does, in Talk.
        if model.sendTyped(choice.reply) {
            stage = nil
            line = ErrandChoices.sent
        } else {
            stage = .blocked
            line = ErrandChoices.notSent
        }
    }

    private func show(_ stage: ErrandStage, id: String) {
        if current != id {
            line = ""
            choices = []
            careNotice = nil
        }
        current = id
        self.stage = stage
    }

    /// Delete All on this Watch: every waiting recording and its file, the screen, and their yes (re-review SHOULD 4:
    /// errands are off until they turn them on again, in memory as in the defaults the sweep empties).
    func wipe() {
        stopAndDeleteAll()
        enabled = false
        defaults.removeObject(forKey: Self.enabledKey)
    }

    private func stopAndDeleteAll() {
        meter?.cancel()
        recorder?.stop()
        recorder = nil
        if let recording { try? FileManager.default.removeItem(at: recording.url) }
        recording = nil
        for capture in outbox.pending { ErrandFiles.delete(capture) }
        outbox = ErrandOutbox()
        persist()
        ErrandFiles.deleteAll()
        stage = nil
        line = ""
        choices = []
        choicesAt = nil
        careNotice = nil
        current = nil
        expiredLine = nil
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(outbox) { defaults.set(data, forKey: Self.outboxKey) }
    }

    /// UI tests (no microphone in the simulator): `-AmikaUITestErrand <stage>` shows a made-up errand in that stage.
    private func showUITestErrand() {
        let args = ProcessInfo.processInfo.arguments
        let raw = args.firstIndex(of: "-AmikaUITestErrand").flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
        let id = "ui-test-errand"
        switch raw.flatMap(ErrandStage.init(rawValue:)) ?? .done {
        case .needsYou:
            settle(ErrandResultPush(id: id, stage: .needsYou, outcome: .needsYou,
                                    line: "You have 2 timers: 5 minutes left; 10 minutes left. Which one should I cancel?",
                                    choices: ErrandChoices.which(count: 2),
                                    timestamp: 0))
        case .blocked:
            settle(ErrandResultPush(id: id, stage: .blocked, outcome: .failed, line: HandsLine.notAllowed, timestamp: 0))
        case .done:
            settle(ErrandResultPush(id: id, stage: .done, outcome: .done, line: "Okay. I'll remind you at 4pm to stretch.", timestamp: 0))
        case let other:
            show(other, id: id)
        }
    }
}

extension ErrandHaptic {
    var kind: HapticKind {
        switch self {
        case .success: .success
        case .retry: .alert  // WKHapticType.retry (Haptics.play)
        case .failure: .failure
        }
    }
}

/// The recordings' folder: Caches (never backed up), one file per errand, named by its id only.
enum ErrandFiles {
    static var folder: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("errands", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    static func url(_ name: String) -> URL { folder.appendingPathComponent(name) }

    static func delete(_ capture: ErrandCapture) { try? FileManager.default.removeItem(at: url(capture.fileName)) }

    static func deleteAll() { try? FileManager.default.removeItem(at: folder) }
}

// MARK: - The Errand screen

struct ErrandView: View {
    @Bindable var model: WatchViewModel
    private var store: ErrandStore { ErrandStore.shared }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                if !store.enabled {
                    Text(ErrandStore.consentLine).font(.footnote).multilineTextAlignment(.center)
                        .accessibilityIdentifier("errandConsent")
                    Button("Turn On Errands") { store.turnOn() }
                        .accessibilityIdentifier("errandTurnOn")
                } else {
                    Button(action: store.tap) {
                        Label(store.isRecording ? "Done" : "Errand", systemImage: store.isRecording ? "stop.fill" : "mic.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(AmikaPrimaryButtonStyle())
                    .handGestureShortcut(.primaryAction)  // Double Tap starts and stops it, as on Talk
                    .accessibilityLabel(store.isRecording ? "Stop and send the errand" : "Start an errand")
                    .accessibilityIdentifier("errandButton")
                    if let stage = store.stage {
                        Label(stage.title, systemImage: stage.symbol)
                            .font(.headline)
                            .accessibilityLabel(stage.title)
                            .accessibilityIdentifier("errandStage")
                    }
                    // The one card (WristCard): another errand does not take it down, and Close is here too (review-64).
                    if let card = model.crisisCard {
                        CrisisCardView(card: card, announceKey: store.care ? store.current ?? "errand" : model.crisisCardKey,
                                       onClose: { model.closeCrisisCard() })
                    }
                    if !store.care, !store.line.isEmpty {
                        Text(store.line).font(.footnote).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("errandLine")
                    }
                    ForEach(store.choices, id: \.self) { choice in
                        Button(choice.label) { store.choose(choice, model: model) }
                            .accessibilityLabel(choice.label.hasSuffix(".") ? "Choice \(choice.label.dropLast())" : choice.label)
                            .accessibilityIdentifier("errandChoice")
                    }
                    // ways-in take 6: where the iPhone is, from the session itself (never a guess).
                    let link = WatchResilience.shared.linkStatus
                    Label(link.line, systemImage: link.symbol)
                        .font(.footnote).foregroundStyle(link == .notReachable ? .orange : .secondary)
                        .accessibilityIdentifier("errandLink")
                    if let waiting = store.outbox.waitingLine {
                        Text(waiting).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("errandWaiting")
                    }
                    if let expired = store.expiredLine {
                        Text(expired).font(.footnote).foregroundStyle(.orange).accessibilityIdentifier("errandExpired")
                    }
                    if store.droppedOldest {
                        Text("Too many errands waiting: the oldest was removed").font(.footnote).foregroundStyle(.orange)
                    }
                    Button("Turn Off Errands", role: .destructive) { store.turnOff() }
                        .accessibilityHint(ErrandStore.offLine)
                        .accessibilityIdentifier("errandTurnOff")
                    Text(ErrandStore.offLine).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(8)
        }
        .navigationTitle("Errand")
        .onAppear { store.resendWaiting() }
    }
}

/// Home's row for the Errand screen (under the button grid, so the grid's four stay as they are). The screen opens
/// from Home's navigationDestination, which the Errand control's request also opens (ErrandRequestMailbox).
struct ErrandHomeRow: View {
    @Binding var open: Bool

    var body: some View {
        Button { open = true } label: {
            Label("Errand", systemImage: "checklist.checked").frame(maxWidth: .infinity)
        }
        .accessibilityLabel("Errand: say one thing for Amika to do")
        .accessibilityIdentifier("homeErrand")
    }
}
