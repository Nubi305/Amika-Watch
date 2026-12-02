// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import Observation
import WatchKit
import AmikaCore

enum LookPhase: Equatable {
    case idle
    case asking
    case sees(String, Date)
    case failed(String)

    var label: String {
        switch self {
        case .idle: "Look Now"
        case .asking: "Asking phone to look..."
        case .sees(let text, _): "She sees: \(text)"
        case .failed(let text): text
        }
    }
}

/// Everything the Watch screens show. Logic lives in AmikaCore (tested on Linux); this only wires it to the system.
@MainActor
@Observable
final class WatchViewModel {
    // Talk
    private(set) var talk = TalkMachine()
    private(set) var transcript: [String] = []
    private(set) var lastAmikaText = UserDefaults.standard.string(forKey: Keys.lastText) ?? "Hi, I'm Amika."
    /// Lite Amika (docs/LITE.md): the last reply came from the iPhone's on-device model.
    private(set) var lastReplyMode = ReplyMode(rawValue: UserDefaults.standard.string(forKey: "amika.lastReplyMode") ?? "") ?? .full
    // Digest (cached so wrist raise shows it at once, spec 16.1)
    private(set) var digest: DigestPush?
    private(set) var digestUpdatedAt: Date?
    var filter: DigestFilter = .all
    // Look
    private(set) var look: LookPhase = .idle
    // Status
    private(set) var settings = AmikaSettings()
    private(set) var iPhoneReachable = false
    private(set) var banner: String?
    private(set) var bridgeConnected = true
    private(set) var openAmikaConnected = true
    // Amika Lab (docs/LAB.md)
    let lab = WatchLab()

    private let connectivity: WatchConnectivityManager
    private let recorder = MicRecorder()
    private let player = VoicePlayer()
    private let uiTestMode = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
    private var talkId = ""
    private var sessionId = UUID().uuidString
    private var lastTurnAt = Date.distantPast
    private var sentChunks: [Int: Data] = [:]
    private var chunkIndex = 0
    private var playback = PlaybackBuffer()
    private var replyText = ""
    private var replyFallback = false
    private var replyHasAudio = false
    private var lookId = ""
    private var ticker: Timer?

    init(connectivity: WatchConnectivityManager = .shared) {
        self.connectivity = connectivity
        loadCache()
        connectivity.onMessage = { [weak self] in self?.handle($0) }
        connectivity.onReachability = { [weak self] reachable in
            self?.iPhoneReachable = reachable
            self?.banner = reachable ? nil : "iPhone not connected"
        }
        connectivity.onActivationFailed = { [weak self] _ in self?.banner = "Watch not paired - Check iPhone" }
        player.onFinished = { [weak self] in self?.event(.audioFinished) }
        player.onFailed = { [weak self] in self?.event(.audioFailed) }
        recorder.onChunk = { [weak self] chunk in Task { @MainActor in self?.sendChunk(chunk, isFinal: false) } }
        recorder.onSilence = { [weak self] in Task { @MainActor in self?.stopListening() } }
        if uiTestMode { iPhoneReachable = true }
        if uiTestMode, ProcessInfo.processInfo.arguments.contains("-AmikaSeedLite") {
            lastAmikaText = "I'm here, the short version of me. Your PC is asleep."
            lastReplyMode = .lite
        }
        configureLab()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    var needsReplyCount: Int { digest?.needsReplyCount ?? 0 }

    var visibleItems: [DigestItem] { filter.apply(digest?.items ?? []) }

    // MARK: - Talk (spec 4.6)

    func tapTalk() {
        if case .listening = talk.state { stopListening(); return }
        Haptics.play(.click, enabled: settings.haptics)
        if uiTestMode {
            event(.tapTalk(reachable: true, micAllowed: true))
            return
        }
        Task {
            let allowed = await AVAudioApplication.requestRecordPermission()
            event(.tapTalk(reachable: connectivity.isReachable, micAllowed: allowed))
            guard case .listening = talk.state else {
                Haptics.play(.failure, enabled: settings.haptics)
                return
            }
            startListening()
        }
    }

    func stop() {
        if case .listening = talk.state { _ = recorder.stop() }
        player.stop()
        if !talkId.isEmpty { connectivity.send(.talkInterrupted(id: talkId, timestamp: now)) { _ in } }
        petPreviousTalk = .none  // Amika Pet: a turn the user stopped ends with no mood
        event(.stop)
        finishTalk()
    }

    private func startListening() {
        if Date().timeIntervalSince(lastTurnAt) > 300 { sessionId = UUID().uuidString }  // spec 18.2: 5 min idle = new session
        talkId = UUID().uuidString
        chunkIndex = 0
        sentChunks = [:]
        replyText = ""
        playback = PlaybackBuffer()
        player.reset()
        do {
            try VoicePlayer.activateSession()
            try recorder.start()
        } catch {
            banner = "Mic not available"
            event(.recordingEnded(hadAudio: false))
            finishTalk()
        }
    }

    private func stopListening() {
        guard case .listening = talk.state else { return }
        let rest = recorder.stop()
        let hadAudio = chunkIndex > 0 || !rest.isEmpty
        sendChunk(rest, isFinal: true)
        lab.talkRecordEnded(talkId)
        event(.recordingEnded(hadAudio: hadAudio))
    }

    private func sendChunk(_ data: Data, isFinal: Bool) {
        guard !talkId.isEmpty else { return }
        let index = chunkIndex
        chunkIndex += 1
        sentChunks[index] = data
        let chunk = TalkChunk(id: talkId, sessionId: sessionId, audioData: data, chunkIndex: index,
                              totalChunks: isFinal ? index + 1 : -1, isFinal: isFinal, timestamp: now, context: WatchContext())
        connectivity.send(.talkRequest(chunk)) { [weak self] _ in
            Task { @MainActor in self?.banner = "iPhone not reachable - Open iPhone app" }
        }
    }

    private func finishTalk() {
        VoicePlayer.deactivateSession()
        lastTurnAt = Date()
    }

    private func event(_ e: TalkEvent) {
        let mustStopRecorder = talk.handle(e, now: Date().timeIntervalSince1970)
        if mustStopRecorder, case .thinking = talk.state { stopRecorderAfterCap() }
        if case .failed = talk.state { finishTalk() }
        if case .idle = talk.state { finishTalk() }
    }

    private func stopRecorderAfterCap() {
        let rest = recorder.stop()
        sendChunk(rest, isFinal: true)
        lab.talkRecordEnded(talkId)
    }

    private func tick() {
        event(.tick)
        if case .asking = look, Date().timeIntervalSince1970 - lookStartedAt > 10 {
            look = .failed("Phone didn't respond - is it locked?")  // spec 16.5
            lab.lookAnswered(ok: false)
            Haptics.play(.failure, enabled: settings.haptics)
        }
    }

    // MARK: - Look (spec 4.7)

    private var lookStartedAt: TimeInterval = 0

    func lookNow(camera: CameraSide = .back) {
        guard settings.manualLook else { look = .failed("Look is off in Settings"); return }
        guard connectivity.isReachable || uiTestMode else { look = .failed("Need your phone nearby for Amika to see."); return }
        lookId = UUID().uuidString
        lookStartedAt = Date().timeIntervalSince1970
        look = .asking
        connectivity.send(.lookRequest(LookAsk(id: lookId, timestamp: now, source: .watchButton, camera: camera))) { [weak self] _ in
            Task { @MainActor in self?.look = .failed("Need your phone nearby for Amika to see.") }
        }
    }

    // MARK: - Digest (spec 4.1 screen 2, 4.4)

    func refreshDigest() {
        let queued = !connectivity.sendOrQueue(.digestRequest(id: UUID().uuidString, timestamp: now))
        if queued { banner = "Queued - will send when iPhone connects" }
    }

    func reply(to item: DigestItem, text: String) {
        let ask = ReplyAsk(id: UUID().uuidString, timestamp: now, threadId: item.id, source: item.source, text: text, confirmed: true)
        if !connectivity.sendOrQueue(.replyRequest(ask)) { banner = "Queued - will send when iPhone connects" }
    }

    var digestFreshness: String? {
        digestUpdatedAt.flatMap { DigestText.freshness(updatedAt: $0, now: Date()) }
    }

    // MARK: - incoming

    private func handle(_ message: WCMessage) {
        switch message {
        case .talkReply(let r) where r.id == talkId:
            if !r.textChunk.isEmpty { replyText += r.textChunk }
            if r.textIsFinal { petReplyAvatar = AvatarState(bridge: r.avatarState) }
            replyFallback = replyFallback || r.fallback
            lab.talkAudioArrived(talkId)
            if let chunk = r.audioChunk {
                replyHasAudio = true
                playback.add(index: r.audioChunkIndex, data: chunk, isFinal: r.audioIsFinal)
                let ready = playback.takePlayable()
                if !ready.isEmpty {
                    player.enqueue(ready, isLast: playback.isFinished)
                    lab.talkPlaybackStarted(talkId)
                }
                if let gap = playback.gap { connectivity.send(.chunkMissing(id: talkId, missingIndex: gap, timestamp: now)) { _ in } }
            }
            if r.textIsFinal {
                lastReplyMode = r.mode
                UserDefaults.standard.set(r.mode.rawValue, forKey: "amika.lastReplyMode")  // the badge survives a relaunch
                lastAmikaText = replyText
                UserDefaults.standard.set(replyText, forKey: Keys.lastText)
                transcript.append(replyText)
                event(.reply(text: replyText, hasAudio: replyHasAudio, fallback: replyFallback))
                if !replyHasAudio && settings.voice {
                    player.speak(replyText, speed: settings.voiceSpeed)
                    lab.talkPlaybackStarted(talkId)
                }
                if !settings.voice { event(.audioFinished) }
            }
        case .chunkMissing(let id, let index, _) where id == talkId:
            if let data = sentChunks[index] {
                let chunk = TalkChunk(id: talkId, sessionId: sessionId, audioData: data, chunkIndex: index, totalChunks: -1,
                                      isFinal: false, timestamp: now, context: WatchContext())
                connectivity.send(.talkRequest(chunk)) { _ in }
            }
        case .talkTimeout(let id, _) where id == talkId:
            event(.timeoutFromPhone)
            Haptics.play(.failure, enabled: settings.haptics)
        case .lookReply(let r) where r.id == lookId:
            lab.lookAnswered(ok: r.error.isEmpty)
            if r.error.isEmpty {
                look = .sees(r.description, Date())
                Haptics.play(.success, enabled: settings.haptics)
                if settings.voice { player.speak(r.description, speed: settings.voiceSpeed) }
            } else {
                look = .failed(r.description.isEmpty ? r.error : r.description)
                if settings.voice, !r.description.isEmpty { player.speak(r.description, speed: settings.voiceSpeed) }
            }
        case .digestPush(let push):
            let hadNeeds = needsReplyCount
            digest = push
            digestUpdatedAt = Date()
            saveCache()
            if push.needsReplyCount > hadNeeds { Haptics.play(.alert, enabled: settings.haptics) }
            publishPet()
            Task { await HourlyScheduler.shared.replan() }  // hourly: the next lines say the new digest
        case .bridgeStatus(let status):
            bridgeConnected = status.bridgeConnected
            openAmikaConnected = status.openAmikaConnected
            if !status.bridgeConnected {
                banner = digestFreshness.map { "Bridge offline - \($0.lowercased())" } ?? "Bridge offline - Check PC is on"
            } else if !status.openAmikaConnected {
                banner = "Amika is sleeping - her brain is down"
            } else if banner?.hasPrefix("Bridge offline") == true || banner?.hasPrefix("Amika is sleeping") == true {
                banner = nil
            }
        case .settings(let sync):
            settings = sync.settings
            UserDefaults.standard.set(message.dictionary(), forKey: Keys.settings)
            Task { await HourlyScheduler.shared.replan() }  // hourly: quiet hours and toggles may have changed
        case .replyResult(let r):
            Haptics.play(r.success ? .success : .failure, enabled: settings.haptics)
            banner = r.success ? "Sent" : "Not sent - \(r.error)"
        default:
            ApprovalsWatchModel.shared.handle(message)  // v1.5 approvals and jobs (ApprovalCard.swift)
        }
    }

    // MARK: - cache (spec 16.8: last digest, last text, settings)

    private enum Keys {
        static let digest = "amika.digest"
        static let digestAt = "amika.digestAt"
        static let lastText = "amika.lastText"
        static let settings = "amika.settings"
    }

    private func saveCache() {
        guard let digest else { return }
        UserDefaults.standard.set(WCMessage.digestPush(digest).dictionary(), forKey: Keys.digest)
        UserDefaults.standard.set(digestUpdatedAt, forKey: Keys.digestAt)
    }

    private func loadCache() {
        let defaults = UserDefaults.standard
        if let d = defaults.dictionary(forKey: Keys.digest), case .digestPush(let push)? = WCMessage(dictionary: d) {
            digest = push
            digestUpdatedAt = defaults.object(forKey: Keys.digestAt) as? Date
        }
        if let s = defaults.dictionary(forKey: Keys.settings), case .settings(let sync)? = WCMessage(dictionary: s) {
            settings = sync.settings
        }
    }

    private var now: TimeInterval { Date().timeIntervalSince1970 }

    // MARK: - Amika Lab (docs/LAB.md): wires the Lab to the real audio, haptics, link and battery

    private func configureLab() {
        connectivity.onLab = { [weak self] in self?.lab.handle($0) }
        guard !uiTestMode else { return }  // UI tests keep the Lab's no-op ports: no mic, no iPhone
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
        var ports = WatchLabPorts()
        ports.send = { [weak self] wire in self?.connectivity.sendLab(wire) ?? false }
        ports.transfer = { [weak self] wire in self?.connectivity.transferLab(wire) }
        ports.playPCM = { [weak self] pcm in
            guard let self else { return }
            try? VoicePlayer.activateSession()
            player.reset()
            player.enqueue([pcm], isLast: true)
        }
        ports.speak = { [weak self] text in self?.player.speak(text, speed: .normal) }
        ports.haptic = { kind in Haptics.play(kind, enabled: true) }
        ports.record = { [weak self] seconds in await self?.labRecord(seconds: seconds) ?? Data() }
        ports.look = { [weak self] in self?.lookNow() }
        ports.reachable = { [weak self] in self?.connectivity.isReachable ?? false }
        ports.battery = {
            let device = WKInterfaceDevice.current()
            guard device.batteryLevel >= 0 else { return nil }
            return (Double(device.batteryLevel), device.batteryState == .charging || device.batteryState == .full)
        }
        lab.ports = ports
        if ProcessInfo.processInfo.arguments.contains("-AmikaLabWCSelfTest") {
            Task { [lab] in await lab.selfTestWC() }
        }
    }

    /// Records `seconds` of mic for the loopback check, outside any Talk turn. Nothing is sent or kept.
    private func labRecord(seconds: TimeInterval) async -> Data {
        guard case .idle = talk.state else { return Data() }
        guard await AVAudioApplication.requestRecordPermission() else { return Data() }
        let box = LabAudioBox()
        let talkChunk = recorder.onChunk
        recorder.onChunk = { chunk in box.append(chunk) }
        defer { recorder.onChunk = talkChunk }
        do {
            try VoicePlayer.activateSession()
            try recorder.start()
        } catch {
            return Data()
        }
        try? await Task.sleep(for: .seconds(seconds))
        box.append(recorder.stop())
        return box.data
    }

    // MARK: - Amika Pet (pet piece; logic in Pet/WatchPet.swift)

    /// Helper jobs and pending approvals, set by the jobs/approvals piece once it lands.
    var petJobs = PetJobs()
    var petApprovals = 0
    var petOutcome: PetOutcome?
    var petClock = Date()
    @ObservationIgnored var petPreviousTalk: PetTalkPhase = .none
    /// avatar_state of the last reply (the Bridge's mapping of OpenAmika's emotion, M4): her mood after the turn.
    @ObservationIgnored var petReplyAvatar: AvatarState = .talking
    @ObservationIgnored var petReloadGuard = ComplicationReloadGuard()
}

/// Collects mic chunks from the audio thread for the Lab's loopback check.
private final class LabAudioBox: @unchecked Sendable {
    private let lock = NSLock()
    private var collected = Data()

    func append(_ chunk: Data) { lock.withLock { collected.append(chunk) } }

    var data: Data { lock.withLock { collected } }
}

// MARK: - hourly (docs/HOURLY.md), appended by the hourly piece

extension WatchViewModel {
    /// Hands the hourly scheduler what it plans from and books the first background refresh.
    func startHourly() {
        let scheduler = HourlyScheduler.shared
        scheduler.inputs = { [weak self] in
            guard let self else { return (AmikaSettings(), nil) }
            let snapshot = self.digest.map {
                HourlyDigestInfo(summary: $0.summary, needsReplyCount: $0.needsReplyCount,
                                 receivedAt: self.digestUpdatedAt ?? .distantPast)
            }
            return (self.settings, snapshot)
        }
        scheduler.onOpenDigest = { [weak self] in self?.refreshDigest() }
        scheduler.isTalking = { [weak self] in self.map { $0.talk.state != .idle } ?? false }
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        scheduler.scheduleNextRefresh()
        Task {
            await scheduler.requestPermission()
            await scheduler.replan()
        }
    }
}
