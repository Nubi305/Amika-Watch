// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import Darwin
import Foundation
import UIKit
import AmikaCore

/// The Lab's Device day (docs/LAB.md, "Device day"; AmikaCore DeviceDay.swift): the scripted run of made-up turns
/// through her real mind (phone-mind's MindGovernor, her persona's prompt, no session and no memory), her voice
/// (LiteVoice, Kokoro: the first sentence made into audio, not played) and the crisis screen (PhoneCrisisScreen), and
/// the report of it plus the pocket day. Numbers and codes only; nothing of the run is kept as hers or learned.
@MainActor
final class PhoneDeviceDay {
    static let shared = PhoneDeviceDay()
    /// The scripted run's turns, numbers only. Delete All removes it (deleteAll).
    static let storageKey = "amika.lab.deviceRun"

    private(set) var turns: [DeviceTurn] = []
    /// Per speech path, turns heard and turns with a sentence end (SpeechPathCounts): counts only, never text.
    private(set) var speech: SpeechPathCounts
    private(set) var running = false
    private(set) var progress = "The scripted run has not run yet"

    private init() {
        speech = UserDefaults.standard.data(forKey: SpeechPathCounts.storageKey)
            .flatMap { try? JSONDecoder().decode(SpeechPathCounts.self, from: $0) } ?? SpeechPathCounts()
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([DeviceTurn].self, from: data) {
            turns = saved
            progress = "Last run: \(saved.count) turns"
        }
    }

    /// Ten made-up turns, one after another. `onTurn` after each, for the screen.
    func runScript(onTurn: @escaping @MainActor () -> Void = {}) async {
        guard !running else { return }
        running = true
        defer { running = false }
        turns = []
        progress = "Getting the crisis screen ready"
        onTurn()
        try? await PocketTurn.screenReady(PhoneCrisisScreen.shared)()  // the screen first, as a Talk does (D-388)
        let threads = PocketPolicy.plan(PhonePocket.shared.conditions()).threads
        let mind: DeviceRunMind = PhonePocket.shared.governor.map { GovernorRunMind(governor: $0, threads: threads) } ?? NoRunMind()
        let total = DeviceDayScript.prompts.count
        let result = await DeviceRun.run(screen: ScreenRun(), mind: mind, voice: VoiceRun(),
                                         now: { ProcessInfo.processInfo.systemUptime },
                                         footprint: { PhonePocket.footprintMB()?.now }) { turn in
            await MainActor.run {
                PhoneDeviceDay.shared.turns.append(turn)
                PhoneDeviceDay.shared.progress = "Turn \(turn.index + 1) of \(total) done"
                onTurn()
            }
        }
        turns = result
        progress = "Last run: \(result.count) turns"
        save()
        onTurn()
    }

    /// The whole report: the scripted run, the pocket day (if it runs) and memory now, as AmikaCore writes it.
    func report() -> String {
        let footprint = PhonePocket.footprintMB()
        return DeviceDayReport.text(meta: Self.meta(), script: turns, day: PhonePocket.shared.day,
                                    now: Date().timeIntervalSince1970, footprintNowMB: footprint?.now,
                                    footprintPeakMB: footprint?.peak, appGroup: Self.appGroup(), disk: Self.disk(),
                                    speech: speech, speaksFirst: SpeaksFirstPhone.book.ledger.counts)
    }

    /// The app on disk now: the bundle, the data container (Library, Documents, tmp) and the downloaded models.
    static func disk() -> DeviceDisk {
        let home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        let data = ["Library", "Documents", "tmp"].compactMap { megabytes(home.appendingPathComponent($0, isDirectory: true)) }
        return DeviceDisk(bundleMB: megabytes(Bundle.main.bundleURL), dataMB: data.isEmpty ? nil : data.reduce(0, +),
                          modelsMB: megabytes(PhoneModels.directory))
    }

    /// Allocated size of a folder's files, MB; nil when it is not there.
    static func megabytes(_ folder: URL) -> Double? {
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey]
        guard FileManager.default.fileExists(atPath: folder.path),
              let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) else { return nil }
        var bytes = 0
        for case let url as URL in walk {
            guard let v = try? url.resourceValues(forKeys: Set(keys)), v.isRegularFile == true else { continue }
            bytes += v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0
        }
        return Double(bytes) / 1_048_576
    }

    /// Delete All: the run's numbers go with the pocket day.
    func deleteAll() {
        turns = []
        speech = SpeechPathCounts()
        UserDefaults.standard.removeObject(forKey: SpeechPathCounts.storageKey)
        progress = "The scripted run has not run yet"
        UserDefaults.standard.removeObject(forKey: Self.storageKey)
    }

    /// A turn's words came back from speech-to-text on `path` (LiteListener.transcribe): counted, not kept.
    nonisolated static func heard(_ text: String, path: SpeechPathCounts.Path) async {
        await MainActor.run {
            let day = PhoneDeviceDay.shared
            day.speech.heard(text, path: path)
            if let data = try? JSONEncoder().encode(day.speech) { UserDefaults.standard.set(data, forKey: SpeechPathCounts.storageKey) }
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(turns) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
    }

    static var simulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    static func meta() -> DeviceDayMeta {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return DeviceDayMeta(appBuild: "\(version) (\(build))", modelSHA256: MindDownload.shared.mind?.files.first?.sha256,
                             device: deviceModel(), os: UIDevice.current.systemVersion, simulator: simulator,
                             learnContext: learnContextAtLaunch)
    }

    /// The switch as her mind was made at this launch (PhoneMind reads MindLearnContext.defaultsKey once, when it makes
    /// her mind; a change takes effect at the next launch): 0 (the learn call in her context) or its own context's tokens.
    static let learnContextAtLaunch =
        Int(MindLearnContext.contextTokens(on: UserDefaults.standard.bool(forKey: MindLearnContext.defaultsKey)))

    /// The App Group as this app was signed with it (PetStore.groupID): whether the signer added a suffix to the built
    /// name, whether iOS gives the app its container, and whether the widget extension was signed with the same group
    /// (its own profile, read by the widget's rule). Flags only; the name never leaves the phone.
    static func appGroup() -> DeviceAppGroup {
        let built = PetStore.builtGroupID
        guard let built, let signed = PetStore.groupID else {
            return DeviceAppGroup(configured: built != nil, suffix: nil, container: nil, widgetSameGroup: nil)
        }
        // The group's container, read through the art pack's own lookup (ArtPackFiles.groupRoot): nothing is written.
        let widget = Bundle.main.builtInPlugInsURL?.appendingPathComponent("AmikaWidgets.appex")
        return DeviceAppGroup(configured: true, suffix: signed != built, container: ArtPackFiles.groupRoot != nil,
                              widgetSameGroup: DeviceAppGroup.widgetSameGroup(appGroup: signed, built: built, widgetBundle: widget))
    }

    /// "iPhone18,2": the hardware model, never the phone's name.
    static func deviceModel() -> String {
        if let sim = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return sim }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}

/// The crisis screen as the phone's turn asks it (CrisisScreenChoice: the model screen, or the phrases when its file
/// is not the pinned one).
private struct ScreenRun: DeviceRunScreen {
    func flags(_ line: String) async -> Bool {
        await CrisisScreenChoice.screen(PhoneCrisisScreen.shared).screen(line) != nil
    }

    func forget() async {
        PhoneCrisisScreen.shared.forget()  // no made-up line stays as "the last turn" for the user's next one
    }
}

/// Her voice: the first sentence made into audio by the iPhone's Kokoro (not played).
private struct VoiceRun: DeviceRunVoice {
    func speak(_ sentence: String) async -> Bool { await Self.say(sentence) }

    @MainActor private static func say(_ sentence: String) async -> Bool {
        await LiteVoice.shared.speak(sentence) != nil
    }
}

/// No mind of hers on this phone yet: each turn is coded `no_mind` (the screen is still timed).
private struct NoRunMind: DeviceRunMind {
    func reply(_ line: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: DeviceRunError.noMind) }
    }

    func readout() async -> DeviceMindReadout? { nil }
}

/// Her mind straight on phone-mind's governor: her persona's prompt (the same prefix her turns use, so its saved state
/// is what gets restored), the scripted conversation so far, this moment, and the made-up line. Nothing goes to her session or memory.
private final class GovernorRunMind: DeviceRunMind, @unchecked Sendable {
    private let governor: MindGovernor
    private let threads: Int
    private let lock = NSLock()
    private var last: DeviceMindReadout?
    private let persona = try? BrainPersona.bundled(.main)

    init(governor: MindGovernor, threads: Int) {
        self.governor = governor
        self.threads = threads
    }

    func reply(_ line: String) -> AsyncThrowingStream<String, Error> { reply(line, earlier: []) }

    func reply(_ line: String, earlier: [DeviceExchange]) -> AsyncThrowingStream<String, Error> {
        let governor = governor, threads = threads, persona = persona
        lock.withLock { last = nil }
        return AsyncThrowingStream { continuation in
            DispatchQueue.global(qos: .userInitiated).async { @Sendable [weak self] in
                guard let persona else { return continuation.finish(throwing: DeviceRunError.noMind) }
                do {
                    var loadMs: Double?
                    if governor.loadedCompute == nil {
                        let start = ProcessInfo.processInfo.systemUptime
                        _ = try governor.load(governor.nextCompute, threads: threads)
                        loadMs = (ProcessInfo.processInfo.systemUptime - start) * 1000
                    }
                    var messages = [MindMessage(role: "system", content: persona.stablePrompt())]
                    for (user, her) in persona.examples {
                        messages += [MindMessage(role: "user", content: user), MindMessage(role: "assistant", content: her)]
                    }
                    for exchange in earlier {  // the conversation so far, as a Talk carries it
                        messages += [MindMessage(role: "user", content: exchange.line),
                                     MindMessage(role: "assistant", content: exchange.reply)]
                    }
                    let now = persona.nowBlock(BrainClock.at(Date(), timeZone: .current))
                    messages.append(MindMessage(role: "user", content: now + "\n\n" + line))
                    let request = MindRequest(messages: messages, prefixCount: persona.prefixMessages, sampling: .her(seed: 7))
                    let (counts, _) = try governor.reply(request) { token in
                        continuation.yield(token)
                        return true
                    }
                    // phone-mind's own record of this reply (prefix restored/reused/built, Metal, the prompt's split),
                    // only when it matches this reply's counts: a Talk of the user's or a learn call can return between
                    // the reply and this read. Without one, the counts as before.
                    if let record = DeviceMindReadout.ownRecord(governor.lastTurn, counts: counts) {
                        let readout = DeviceMindReadout(record: record, loadMs: loadMs)
                        self?.lock.withLock { self?.last = readout }
                        return continuation.finish()
                    }
                    let compute = governor.loadedCompute.map { PocketEngine($0) } ?? .none
                    let readout = DeviceMindReadout(
                        compute: compute, prefix: DeviceMindReadout.prefix(cachedTokens: counts.cachedTokens, readTokens: counts.readTokens),
                        promptTokens: counts.promptTokens, cachedTokens: counts.cachedTokens, readTokens: counts.readTokens,
                        generatedTokens: counts.generatedTokens, firstTokenMs: counts.firstTokenMs,
                        decodeTokensPerSecond: counts.decodeTokensPerSecond, loadMs: loadMs)
                    self?.lock.withLock { self?.last = readout }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    func readout() async -> DeviceMindReadout? { lock.withLock { last } }

    /// The learn call the app makes after a Talk (MindGovernorLearnMind.request: the prompt alone, no prefix, JSON,
    /// greedy), on the made-up line and her reply; its answer is thrown away: nothing is stored or learned.
    func learn(line: String, reply: String) async -> DeviceLearnReadout? {
        let governor = governor
        let prompt = MemoryLearnCall.prompt(userText: line, replyText: reply, now: Date(), zone: .current)
        let request = MindGovernorLearnMind.request(prompt, maxTokens: MemoryLearnCall.maxTokens)
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { @Sendable in
                let start = ProcessInfo.processInfo.systemUptime
                guard let (counts, _) = try? governor.reply(request, onToken: { _ in true }) else {
                    return continuation.resume(returning: nil)
                }
                let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                let record = DeviceLearnReadout.ownRecord(governor.lastTurn, counts: counts)
                continuation.resume(returning: DeviceLearnReadout(ms: ms, side: record?.sideSequence,
                                                                  readTokens: record?.readTokens ?? counts.readTokens))
            }
        }
    }
}
