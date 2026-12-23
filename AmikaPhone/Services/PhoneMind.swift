// Her mind on the iPhone (docs/briefs/phone-mind.md, docs/PHONE_FIRST.md). Written on Linux; compiled by the macOS CI.
// llama.cpp (AmikaCore/MindLlama) runs her GGUF; MindGovernor (AmikaCore, tested on Linux) decides GPU or CPU:
// - Metal while the app is in front. On resign-active the GPU reply is cut and the GPU model freed before this
//   returns (iPhone apps get no GPU in the background, F-phone-01; ggml aborts if Metal is revoked).
// - A Talk while the app is not active (a Watch Talk, phone locked) runs the same model on the CPU.
// - The simulator: the CPU only (F-phone-03).
// - Unloaded after the policy's idle time, on a memory warning, and on the CPU with fewer threads when hot.
// Her prefix state lives in Application Support/Mind: readable after first unlock (a locked phone restores it),
// not backed up. The GGUF itself is phone-ship's download: this takes its path and SHA-256.
// The turn flow (PhoneModel) is the lead's to wire: this file only offers `reply`.
// Until MindLlama is linked into the app (project.yml), PhoneMind compiles to nothing; PhoneMindFiles is always
// there, so Delete All can remove her prefix state whatever is linked.
import Foundation

/// Her prefix state on disk: Application Support/Mind (DeleteAll.Store.mindState).
enum PhoneMindFiles {
    /// Created readable after first unlock (a locked phone restores it) and excluded from backup.
    static func stateFolder() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var folder = base.appendingPathComponent("Mind", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                 attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        return folder
    }

    /// Delete All: her prefix state goes (it is rebuilt from her persona at the next Talk). It holds the user's name
    /// and city (her persona, as token ids), so every mind of hers alive also forgets her last prompt: a reply running
    /// is stopped, and the files go again once it is out (MindGovernor.forget; review P-2).
    static func deleteAll() {
        removeFolder()
        lock.lock()
        let alive = minds.compactMap { $0() }
        lock.unlock()
        alive.forEach { $0() }
    }

    static let removeFolder: @Sendable () -> Void = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.removeItem(at: base.appendingPathComponent("Mind", isDirectory: true))
    }

    /// Each PhoneMind's forget, held weakly (nil once that mind is gone).
    private nonisolated(unsafe) static var minds: [@Sendable () -> (@Sendable () -> Void)?] = []
    private static let lock = NSLock()
    static func register(_ forget: @escaping @Sendable () -> (@Sendable () -> Void)?) {
        lock.lock(); minds.append(forget); lock.unlock()
    }
}

#if canImport(MindLlama)
import AmikaCore
import MindLlama
import UIKit
import os

final class PhoneMind: @unchecked Sendable {
    /// Where her GGUF is and what it must hash to (phone-ship's download manager provides both).
    struct Model: Sendable, Equatable {
        var path: String
        var sha256: String
    }

    let governor: MindGovernor
    let engine: MindLlamaEngine
    private var observers: [NSObjectProtocol] = []
    private var idleTimer: Timer?

    static var gpuAvailable: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        crashGuard.rung == .gpu  // crash-hunt: after a crash inside her GPU work on this build, the CPU
        #endif
    }

    /// crash-hunt (AmikaCore MindCrashGuard): the app died inside her mind's work on this build: a rung down each
    /// time (GPU, CPU, off). crash-shield step 4: her mind's view of the app's one SubsystemGuard (AppCrashShield), so
    /// one record and one set of markers cover her mind, voice, 3D look and art pack. Read at launch.
    static let memoryLog = Logger(subsystem: "amika.phone", category: "her-mind")

    static let crashGuard: MindCrashGuard = {
        let made = MindCrashGuard(subsystems: AppCrashShield.shared.guards,
                                  breadcrumbs: AppCrashShield.shared.breadcrumbs)
        if let crashed = made.crashedIn {
            AmikaLog.app.error("her mind: the last run ended inside \(crashed.rawValue, privacy: .public) work; now \(made.rung.rawValue, privacy: .public)")
        }
        return made
    }()

    @MainActor
    init(model: Model, policy: MindPolicy = MindPolicy(gpuAvailable: PhoneMind.gpuAvailable,
                                                         cores: ProcessInfo.processInfo.activeProcessorCount)) {
        var config = MindLlamaConfig(modelPath: model.path, modelSHA256: model.sha256, stateFolder: PhoneMindFiles.stateFolder())
        // The learn call in a context of its own, so her next turn reads only what is new: on where the iPhone has the
        // memory (MindLearnContext.isOn), and the Lab's switch decides once touched. Read here, once: a change takes
        // effect at the next launch.
        let side = MindLearnContext.contextTokens(on: MindLearnContext.isOnHere())
        config.sideSequence = side > 0
        config.sideContextTokens = side
        engine = MindLlamaEngine(config: config)
        MindLlamaEngine.onPrefixSaved = { @Sendable url in
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                                   ofItemAtPath: url.path)
        }
        // mind-up's memory guard (review-63 MUST 2), asked before every load of this file, after the governor's own
        // old model is unloaded: a mind bigger than her current one (the 12B) loads only with its measured peak free.
        // Refused, nothing reaches llama.cpp (so no crash marker, and her current mind's rung is untouched): the reply
        // throws, and she goes back to her current mind, Settings saying why.
        let sha = model.sha256
        let loadCheck: @Sendable () -> Error? = {
            let reading = UInt64(os_proc_available_memory())
            guard case let .stayOnCurrent(needed, available) = MindLoadGuard.verdict(
                sha256: sha, availableBytes: reading == 0 ? nil : reading) else { return nil }
            Self.memoryLog.error("her mind: the new mind not loaded, memory short")
            Task { @MainActor in MindDownload.shared.stayOnCurrent(note: MindLoadGuard.line(needed: needed, available: available)) }
            return MindLoadShort(needed: needed, available: available)
        }
        governor = MindGovernor(engine: GuardedMindEngine(engine, crashGuard: Self.crashGuard), policy: policy,
                                appActive: UIApplication.shared.applicationState == .active, loadCheck: loadCheck)
        // crash-read sweep, site 4, hardening: both Delete All callers are @MainActor today (PhoneModel), but the list
        // is a static any thread can reach; @Sendable, so a later off-main caller is never main-actor checked.
        PhoneMindFiles.register { @Sendable [weak governor] in
            governor.map { g in { @Sendable in g.forget(files: PhoneMindFiles.removeFolder) } }
        }
        governor.setThermal(Self.thermal(ProcessInfo.processInfo.thermalState))
        let center = NotificationCenter.default
        let governor = governor
        // Synchronous on the main thread: when the handler returns, no GPU work of hers is left.
        observers.append(center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { @Sendable _ in
            governor.appWillResignActive()
        })
        observers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { @Sendable _ in
            governor.appDidBecomeActive()
        })
        observers.append(center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { @Sendable _ in
            governor.memoryWarning()
        })
        observers.append(center.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { @Sendable _ in
            governor.setThermal(PhoneMind.thermal(ProcessInfo.processInfo.thermalState))
        })
        idleTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            // crash-hunt: freeing her model is the engine's own work, never the main thread's (how long: not measured)
            DispatchQueue.global(qos: .userInitiated).async { _ = governor.unloadIfIdle() }
        }
        idleTimer?.tolerance = 6  // 10% (swiftui-pro round 2): the system may batch this wake with others
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
        idleTimer?.invalidate()
    }

    static func thermal(_ state: ProcessInfo.ThermalState) -> MindThermal {
        switch state {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        @unknown default: .serious
        }
    }

    /// One reply, off the main thread. `onToken` gets her text as it comes; return false to stop (barge-in).
    func reply(_ request: MindRequest, onToken: @escaping @Sendable (String) -> Bool) async throws -> (MindCounts, MindStop) {
        let governor = governor
        return try await withCheckedThrowingContinuation { continuation in
            Thread.detachNewThread {
                do { continuation.resume(returning: try governor.reply(request, onToken: onToken)) } catch { continuation.resume(throwing: error) }
            }
        }
    }

    /// A look (phone-look): her eyes' projector given to the engine, then the reply with the picture, on a thread of
    /// its own (the engine holds its lock for a whole reply; the main thread never waits on it). The governor runs it
    /// as any reply: the GPU in front, the CPU otherwise, cut by Stop and by resign-active.
    func look(_ request: MindRequest, projector: String,
              onToken: @escaping @Sendable (String) -> Bool) async throws -> (MindCounts, MindStop) {
        let governor = governor
        let engine = engine
        return try await withCheckedThrowingContinuation { continuation in
            Thread.detachNewThread {
                engine.projectorPath = projector
                // Her eyes are freed after each look (phone-look, the lead's D-27836 pass): they hold about 1 GB beside
                // her mind (MindBench look --after on Linux: 2924 MB with her mind, 3943 MB with her eyes, 2965 MB once
                // freed), and her next text turn restores her prefix from its file as before (624 ms vs 668 ms first
                // token). The next look makes them again (0.4 to 3 s measured off the phone; not measured on an iPhone).
                defer { engine.unloadEyes() }
                do { continuation.resume(returning: try governor.reply(request, onToken: onToken)) } catch { continuation.resume(throwing: error) }
            }
        }
    }

    /// Stop, from any thread.
    func stop() { governor.stop() }
}
#endif
