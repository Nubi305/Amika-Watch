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
    private nonisolated(unsafe) static var minds: [() -> (() -> Void)?] = []
    private static let lock = NSLock()
    static func register(_ forget: @escaping () -> (() -> Void)?) {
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
    /// time (GPU, CPU, off). Read once per launch, at the first use; its files hold a rung, a build and counts.
    static let crashGuard: MindCrashGuard = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
        let made = MindCrashGuard(folder: base.appendingPathComponent("MindGuard", isDirectory: true), build: build)
        if let crashed = made.crashedIn {
            AmikaLog.app.error("her mind: the last run ended inside \(crashed.rawValue, privacy: .public) work; now \(made.rung.rawValue, privacy: .public)")
        }
        return made
    }()

    @MainActor
    init(model: Model, policy: MindPolicy = MindPolicy(gpuAvailable: PhoneMind.gpuAvailable)) {
        var config = MindLlamaConfig(modelPath: model.path, modelSHA256: model.sha256, stateFolder: PhoneMindFiles.stateFolder())
        // The Lab switch (off by default): the learn call in a context of its own, so her next turn reads only what is
        // new. Read here, once: a change takes effect at the next launch.
        let side = MindLearnContext.contextTokens(on: UserDefaults.standard.bool(forKey: MindLearnContext.defaultsKey))
        config.sideSequence = side > 0
        config.sideContextTokens = side
        engine = MindLlamaEngine(config: config)
        MindLlamaEngine.onPrefixSaved = { @Sendable url in
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                                   ofItemAtPath: url.path)
        }
        governor = MindGovernor(engine: GuardedMindEngine(engine, crashGuard: Self.crashGuard), policy: policy,
                                appActive: UIApplication.shared.applicationState == .active)
        PhoneMindFiles.register { [weak governor] in
            governor.map { g in { g.forget(files: PhoneMindFiles.removeFolder) } }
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
        // crash-hunt: only her work in front counts as a crash (iOS may end a reply suspended in the background).
        let crashGuard = Self.crashGuard
        crashGuard.setInFront(UIApplication.shared.applicationState != .background)
        observers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { @Sendable _ in
            crashGuard.setInFront(false)
        })
        observers.append(center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { @Sendable _ in
            crashGuard.setInFront(true)
        })
        observers.append(center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { @Sendable _ in
            governor.memoryWarning()
        })
        observers.append(center.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { @Sendable _ in
            governor.setThermal(PhoneMind.thermal(ProcessInfo.processInfo.thermalState))
        })
        idleTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in governor.unloadIfIdle() }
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

    /// Stop, from any thread.
    func stop() { governor.stop() }
}
#endif
