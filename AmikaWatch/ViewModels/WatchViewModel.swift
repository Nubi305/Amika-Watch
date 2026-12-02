// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import Observation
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
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        wireAlwaysListening()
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
    }

    private func tick() {
        event(.tick)
        if case .asking = look, Date().timeIntervalSince1970 - lookStartedAt > 10 {
            look = .failed("Phone didn't respond - is it locked?")  // spec 16.5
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
            replyFallback = replyFallback || r.fallback
            if let chunk = r.audioChunk {
                replyHasAudio = true
                playback.add(index: r.audioChunkIndex, data: chunk, isFinal: r.audioIsFinal)
                // A quiet-hours wake turn is text + haptic only: its audio is dropped (D-007; review B3).
                let ready = replyVoice.playable(playback.takePlayable())
                if !ready.isEmpty { player.enqueue(ready, isLast: playback.isFinished) }
                if let gap = playback.gap { connectivity.send(.chunkMissing(id: talkId, missingIndex: gap, timestamp: now)) { _ in } }
            }
            if r.textIsFinal {
                lastAmikaText = replyText
                UserDefaults.standard.set(replyText, forKey: Keys.lastText)
                transcript.append(replyText)
                event(.reply(text: replyText, hasAudio: replyHasAudio, fallback: replyFallback))
                if !replyHasAudio && replyVoice.speaks { player.speak(replyText, speed: settings.voiceSpeed) }
                if replyVoice.endsWithText { event(.audioFinished) }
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
        case .replyResult(let r):
            Haptics.play(r.success ? .success : .failure, enabled: settings.haptics)
            banner = r.success ? "Sent" : "Not sent - \(r.error)"
        case .listening(let m):
            AlwaysListeningEngine.shared.received(m)
        default:
            break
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
}

// MARK: - Always Listening (D-007): the wake phrase starts a Talk turn

extension WatchViewModel {
    var alwaysListening: AlwaysListeningEngine { .shared }

    /// Connects the Always Listening engine to this model: settings, the iPhone link, and the Talk turn.
    func wireAlwaysListening() {
        let engine = AlwaysListeningEngine.shared
        // UI tests run in one launch (relaunching the watch simulator app is flaky), so -AmikaUITest turns the synced
        // switch on as well: no mic, no iPhone, Start just shows the listening state.
        let uiTestListening = uiTestMode || ProcessInfo.processInfo.arguments.contains("-AmikaUITestListening")
        engine.settingsProvider = { [weak self] in
            var s = self?.settings ?? AmikaSettings()
            if uiTestListening { s.alwaysListening = true }
            return s
        }
        engine.reachability = { [weak self] in self?.connectivity.isReachable ?? false }
        engine.sendMessage = { [weak self] message in self?.connectivity.send(message) { _ in } }
        engine.talkIsIdle = { [weak self] in
            switch self?.talk.state ?? .idle {
            case .listening, .thinking, .speaking: false
            case .idle, .replayOffered, .failed, .paused: true
            }
        }
        engine.onWake = { [weak self] quiet in self?.startTurnFromWakePhrase(quiet: quiet) }
        engine.onTurnFinished = { [weak self] in self?.endQuietWakeTurn() }
        engine.start(uiTestMode: uiTestMode)
    }

    /// The wake phrase was heard: start a Talk turn as a tap would (the TalkModes wake hook once it is merged).
    /// In quiet hours her reply is text + haptic only: `replyVoice` drops its audio for this one turn. The Voice
    /// setting itself is not touched, so a settings sync during the turn cannot undo it.
    func startTurnFromWakePhrase(quiet: Bool) {
        alwaysListening.mutedVoiceForQuietTurn = quiet
        tapTalk()
    }

    /// Whether this reply is heard: the Voice setting, and never in a quiet-hours wake turn.
    var replyVoice: ReplyVoice {
        ReplyVoice(voiceSetting: settings.voice, quietWakeTurn: alwaysListening.mutedVoiceForQuietTurn)
    }

    private func endQuietWakeTurn() {
        alwaysListening.mutedVoiceForQuietTurn = false
    }
}
