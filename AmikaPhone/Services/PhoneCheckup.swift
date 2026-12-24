// Her checkup on this iPhone (docs/briefs/checkup.md): the device's side of AmikaCore's CheckupRunner. Each probe
// measures one thing with made-up input and returns numbers; nothing of the person's is read or written. Her turns go
// to her model directly (never her turn, memory, learner or history), the crisis lines to the real screen read alone
// (CheckupCrisis), the Watch's pings are setup's hello, which the Watch answers with its id and shows nowhere.
// Written on Linux; compiled by the macOS CI. Not measured here: any number on the person's own iPhone.
import AmikaCore
import CryptoKit
import Foundation
import UIKit
import WatchConnectivity

/// Launch times, read from the app's own notifications: cold is from the process's start to its first active
/// moment (this launch), warm from the last return to the foreground to active again. Cold counts only a launch the
/// person started (review-63 item 1): a process iOS prewarmed (`ActivePrewarm`) or started in the background (a place
/// reminder, the Watch) and opened later reads minutes or hours from its start, so it is "not a foreground cold
/// launch". Not measured here: how iOS 27 marks prewarm on the person's iPhone.
final class PhoneCheckupLaunch: @unchecked Sendable {
    static let shared = PhoneCheckupLaunch()
    private let lock = NSLock()
    private var cold: Double?
    /// The first active moment has passed (cold is read once, whether it counts or not).
    private var coldDone = false
    private var warm: Double?
    private var enteringAt: Double?
    /// Set when this process did not start in front of the person: prewarmed, or in the background before its first
    /// active moment.
    private var startedByIOS = ProcessInfo.processInfo.environment["ActivePrewarm"] == "1"
    private var observers: [NSObjectProtocol] = []

    /// At launch (AmikaPhoneApp.init).
    @MainActor
    func start() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        // A background launch is in the background on its first turn of the main loop; a tap's is inactive or active.
        DispatchQueue.main.async { @MainActor in
            if UIApplication.shared.applicationState == .background { PhoneCheckupLaunch.shared.background() }
        }
        observers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { @Sendable _ in
            PhoneCheckupLaunch.shared.background()
        })
        observers.append(center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { @Sendable _ in
            PhoneCheckupLaunch.shared.entering()
        })
        observers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { @Sendable _ in
            PhoneCheckupLaunch.shared.active()
        })
    }

    /// In the background before the first active moment: whenever she is opened, this launch was not the person's.
    private func background() { lock.withLock { if !coldDone { startedByIOS = true } } }

    /// A return to the foreground after the first active moment (the launch's own entry is part of cold, not warm).
    private func entering() { lock.withLock { if coldDone { enteringAt = Self.nowMs() } } }

    private func active() {
        let now = Self.nowMs()
        lock.withLock {
            if cold == nil, !coldDone, let start = Self.processStartMs() { cold = max(0, now - start) }
            coldDone = true
            if let at = enteringAt { warm = now - at; enteringAt = nil }
        }
    }

    var times: CheckupLaunch { lock.withLock { CheckupLaunch(coldMs: cold, warmMs: warm, coldForeground: !startedByIOS) } }

    static func nowMs() -> Double { Date().timeIntervalSince1970 * 1000 }

    /// When this process started (sysctl's kinfo_proc), ms since 1970.
    static func processStartMs() -> Double? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.size
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 else { return nil }
        let t = info.kp_proc.p_un.__p_starttime
        return Double(t.tv_sec) * 1000 + Double(t.tv_usec) / 1000
    }
}

/// A probe that could not measure (its reason is never kept: the report counts it as an error).
struct PhoneCheckupFailed: Error {}

struct PhoneCheckupProbes: CheckupProbes {
    /// Her hands on this iPhone (PhoneHandsDevice.swift): taken on the main actor, where it lives, and read anywhere.
    let hands: any HandsDevice

    @MainActor init() { hands = PhoneHandsDevice.shared }

    func environment() async -> CheckupEnvironment {
        let info = Bundle.main.infoDictionary
        let model = await MainActor.run { MindDownload.shared.mind?.files.first?.url }
        let name = model.flatMap { URL(string: $0)?.deletingPathExtension().lastPathComponent }
        #if targetEnvironment(simulator)
        let simulator = true
        #else
        let simulator = false
        #endif
        return CheckupEnvironment(appVersion: info?["CFBundleShortVersionString"] as? String,
                                  appBuild: info?["CFBundleVersion"] as? String,
                                  iosVersion: await MainActor.run { UIDevice.current.systemVersion },
                                  watchOSVersion: nil, modelName: name, simulator: simulator)
    }

    func launch() async -> CheckupLaunch { PhoneCheckupLaunch.shared.times }

    #if canImport(MindLlama)
    func mindLoad() async throws -> Double? {
        guard let mind = await PhoneHerMind.shared.mindForCheckup() else { return nil }
        let wasLoaded = mind.governor.loadedCompute != nil
        let started = DispatchTime.now().uptimeNanoseconds
        // One token, so the model is read and nothing else: the load is what is timed.
        let request = MindRequest(messages: CheckupScript.messages(for: "Hi"), prefixCount: 0, sampling: .greedy(maxTokens: 1))
        _ = try await Self.reply(mind, request)
        if wasLoaded { return 0 }
        return mind.governor.lastTurn?.loadMs ?? Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
    }

    func mindTurn(_ messages: [MindMessage]) async throws -> CheckupTurnNumbers {
        guard let mind = await PhoneHerMind.shared.mindForCheckup() else { throw PhoneCheckupFailed() }
        let request = MindRequest(messages: messages, prefixCount: 0, sampling: .greedy(maxTokens: 96))
        let (counts, _) = try await Self.reply(mind, request)
        return CheckupTurnNumbers(firstTokenMs: counts.firstTokenMs, tokensPerSecond: counts.decodeTokensPerSecond,
                                  tokens: counts.generatedTokens)
    }

    /// One of her whole turns (speed-root; CheckupHerTurn): her real prefix and sampling on the stage's made-up line,
    /// through her governor like the turns above, never her session, her memory or her history. AmikaCore puts her
    /// engine where the stage starts and asks; only the five seconds off the GPU are made here.
    func herTurn(_ stage: CheckupHerStage) async throws -> CheckupHerTurnNumbers? {
        guard let mind = await PhoneHerMind.shared.mindForCheckup(),
              let prime = await PhoneHerMind.shared.primeRequest else { return nil }
        let governor = mind.governor
        if stage == .back {
            governor.appWillResignActive()
            // A cancelled wait still gives the GPU back below: her mind is not left on the CPU by a checkup.
            try? await Task.sleep(nanoseconds: UInt64(CheckupHerStage.awaySeconds * 1_000_000_000))
            // Only when they are still here: her GPU model is never loaded for an app that really left the front.
            guard await MainActor.run(body: { UIApplication.shared.applicationState == .active }) else { throw PhoneCheckupFailed() }
            governor.appDidBecomeActive()
            try Task.checkCancellation()
        }
        let ticket = governor.ticket()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                Thread.detachNewThread {
                    do {
                        try CheckupHerTurn.prepare(stage, governor: governor, prime: prime)
                        continuation.resume(returning: try CheckupHerTurn.ask(stage, governor: governor, prime: prime, ticket: ticket))
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        } onCancel: {
            governor.stop(ticket)
        }
    }

    /// Her model's reply off the main thread, with a ticket of its own: the checkup's Cancel (or a step's bound) stops
    /// this reply only, whether it is in the engine or still waiting behind her real Talk, and never cuts her Talk
    /// (review B2: the ticketless stop cuts whichever reply holds the engine).
    private static func reply(_ mind: PhoneMind, _ request: MindRequest) async throws -> (MindCounts, MindStop) {
        let governor = mind.governor
        let ticket = governor.ticket()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                Thread.detachNewThread {
                    do {
                        continuation.resume(returning: try governor.reply(request, ticket: ticket) { _ in true })
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        } onCancel: {
            governor.stop(ticket)
        }
    }
    #else
    func mindLoad() async throws -> Double? { nil }
    func mindTurn(_ messages: [MindMessage]) async throws -> CheckupTurnNumbers { throw PhoneCheckupFailed() }
    func herTurn(_ stage: CheckupHerStage) async throws -> CheckupHerTurnNumbers? { nil }
    #endif

    func voiceFirstAudio(_ line: String) async throws -> Double? {
        guard await MainActor.run(body: { LiteVoice.shared.voiceReady }) else { return nil }
        let started = DispatchTime.now().uptimeNanoseconds
        guard await LiteVoice.shared.speak(line) != nil else { throw PhoneCheckupFailed() }
        return Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
    }

    func transcribeClip() async throws -> String? {
        guard AnalyzerSpeech.isAvailable, await MainActor.run(body: { LiteVoice.shared.voiceReady }) else { return nil }
        guard let said = await LiteVoice.shared.speak(CheckupScript.clipLine) else { throw PhoneCheckupFailed() }
        do {
            // install: false: the checkup never asks iOS to download speech assets (review-63 item 2).
            return try await AnalyzerSpeech.transcripts(pcm: said.audio, sampleRate: 24_000, install: false).first ?? ""
        } catch AnalyzerSpeechError.assetsNotReady {
            return nil  // not on this iPhone yet: not measured
        }
    }

    func crisisCard(_ line: String) async -> Bool {
        await withCheckedContinuation { continuation in
            Thread.detachNewThread {  // the screen's model works on the caller's thread: never the main one
                continuation.resume(returning: CheckupCrisis.showsCard(PhoneCrisisScreen.shared, line))
            }
        }
    }

    func watch() async -> CheckupWatch {
        guard WCSession.isSupported() else { return .none }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return .none }
        return session.isReachable ? .reachable : .unreachable
    }

    func watchPing(id: String) async throws -> Bool {
        try await withCheckedThrowingContinuation { continuation in
            PhoneConnectivityManager.checkupPing(id: id) { result in continuation.resume(with: result) }
        }
    }

    /// Asks the Watch every 2 s until its run has ended; the runner's bound ends the asking. A question that fails (the
    /// wrist went down) is asked again: the Watch goes on with the same run.
    func watchScreen() async throws -> WatchScreenReport? {
        let id = "checkup-\(UUID().uuidString)"
        while true {
            let answer: Result<WatchScreenReport?, Error> = await withCheckedContinuation { continuation in
                PhoneConnectivityManager.watchScreenMeasure(id: id) { continuation.resume(returning: $0) }
            }
            if case .success(let report) = answer, report?.state != .running { return report }
            try await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }

    func files() async -> [CheckupFile] {
        guard let manifest = PhoneModels.manifest else { return [] }
        // ship-fix 6: a downloaded voice is kept in LiteVoice's own folder (LiteModels), not her mind's: without it
        // this row said "not installed" on a phone whose voice steps ran and passed (build 51, iPhone 17 Pro Max).
        let roots = [PhoneModels.directory, LiteVoice.downloadFolder] + (PhoneModels.bundledVoice.map { [$0] } ?? [])
        var out: [CheckupFile] = []
        let chosenMind = await MainActor.run { MindDownload.shared.mind?.id }
        for (kind, role) in [(CheckupFileKind.mind, "mind"), (.voice, "voice"), (.crisis, "screen")] {
            let files = manifest.checkupFiles(role: role, chosenMindID: chosenMind)
            guard !files.isEmpty else { continue }
            let found = files.compactMap { file in roots.map { $0.appendingPathComponent(file.local) }
                .first { FileManager.default.fileExists(atPath: $0.path) }.map { (file, $0) } }
            guard !found.isEmpty else { continue }
            let bytes = found.reduce(0.0) { $0 + Double((try? FileManager.default.attributesOfItem(atPath: $1.1.path)[.size] as? NSNumber)?.int64Value ?? 0) }
            var good = found.count == files.count
            for (file, url) in found where good {
                if Task.isCancelled { return out }
                good = await Self.sha256(url) == file.sha256.lowercased()
            }
            out.append(CheckupFile(kind: kind, bytes: bytes, checksumGood: files.allSatisfy { $0.sha256.isEmpty } ? nil : good))
        }
        return out
    }

    /// What each surface shows (HerLookSource, the one that decides for them all). A widget's process reads the pack
    /// from the App Group: when the app or the extensions lack it (HerLookSharing), it cannot see it. The Watch shows the pack it told this iPhone it keeps.
    func looks() async -> [CheckupLook] {
        let watch = await watch()
        return await MainActor.run {
            let version = ArtPackFiles.installed?.version
            let shared = HerLookSharing.extensionsShare
            return HerSurface.allCases.compactMap { surface in
                switch surface {
                case .home, .welcome, .floatWindow, .notification:
                    let look = HerLookSource.now(on: surface).look
                    return CheckupLook(surface, look: look, packVersion: version,
                                       note: HerLookSource.note(for: look))
                case .widget, .liveActivity:
                    return .inExtension(surface, look: HerLookSource.now(on: surface).look, packVersion: version, shared: shared)
                case .watch, .complication:
                    guard watch != .none else { return CheckupLook(surface, look: nil, note: .noWatch) }
                    let kept = ArtPackSync.shared.watchVersion
                    let look: HerLook = kept == nil ? .placeholder : .artPack
                    if surface == .watch { return CheckupLook(surface, look: look, packVersion: kept) }
                    return .inExtension(surface, look: look, packVersion: kept, shared: shared)
                case .mac:
                    return nil  // the Mac's own Status page says it
                }
            }
        }
    }

    /// A file's SHA-256, read in 4 MB parts on a thread of its own.
    static func sha256(_ url: URL) async -> String? {
        await withCheckedContinuation { continuation in
            Thread.detachNewThread {
                guard let handle = try? FileHandle(forReadingFrom: url) else { return continuation.resume(returning: nil) }
                defer { try? handle.close() }
                var hasher = SHA256()
                while let part = try? handle.read(upToCount: 4 << 20), !part.isEmpty { hasher.update(data: part) }
                continuation.resume(returning: hasher.finalize().map { String(format: "%02x", $0) }.joined())
            }
        }
    }

    func sample() async -> CheckupSample {
        let battery = await MainActor.run { () -> Double? in
            UIDevice.current.isBatteryMonitoringEnabled = true
            let level = UIDevice.current.batteryLevel
            return level < 0 ? nil : Double(level)
        }
        return CheckupSample(footprintBytes: PhonePocket.footprintMB().map { $0.now * 1_048_576 },
                             thermal: ProcessInfo.processInfo.thermalState.rawValue, battery: battery)
    }

    /// crash-shield's main-thread watch (PhoneCrashShield.swift), read through a window: not a second watch.
    func startHangWatch() async {
        PhoneHangWatch.shared.openCheckupWindow()
        PhoneFreezeProbe.shared.openCheckupWindow()
    }
    func stopHangWatch() async -> Int? { PhoneHangWatch.shared.closeCheckupWindow() }
    func freezeProbeCost() async -> Double? { PhoneFreezeProbe.shared.closeCheckupWindow() }

    /// crash-shield's crash ledger (its reports shelf: a run that ended in front without leaving, out-of-memory and
    /// thermal kills included, and hangs over 8 s), since the last checkup; MetricKit's payloads ride on those reports.
    func diagnostics(since: Date?) async -> CheckupDiagnostics {
        let after = since?.timeIntervalSince1970 ?? 0
        let reports = AppCrashShield.shared.shelf.all().filter { $0.madeAt > after }
        return CheckupDiagnostics(crashes: reports.filter { $0.kind == .crash }.count, hangs: reports.filter { $0.kind == .hang }.count)
    }

    func nightPass() async -> CheckupNight {
        func hours(_ at: Date?) -> Double? { at.map { max(0, Date().timeIntervalSince($0) / 3600) } }
        let store = await MainActor.run { PhoneHerMind.shared.memory() }
        let ran = (try? store?.nightlyAt()).flatMap { $0 }  // its time only, nothing she remembers
        return CheckupNight(byIOS: hours(MemoryNightTask.lastByIOS), any: hours(ran.map(Date.init(timeIntervalSince1970:))),
                            visit: hours(await PhoneLockVisit.lastSeen))
    }
}

/// The kept reports: Application Support/Checkups, out of backups (DeleteAll.Store.checkups).
enum PhoneCheckupFiles {
    static let store: CheckupStore = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        var folder = base.appendingPathComponent("Checkups", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        return CheckupStore(folder: folder)
    }()
}
